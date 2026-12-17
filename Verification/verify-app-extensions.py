#!/usr/bin/env python3
"""Validate built app extension identities against the project's frozen API docs."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import tempfile

SUFFIXES = {
    'com.apple.broadcast-services-upload': '.ScreenTranslationBroadcast',
    'com.apple.keyboard-service': '.translateKeyboard',
}


def regular_bytes(file):
    if file.is_symlink() or not file.is_file():
        raise ValueError('必须是普通文件：' + str(file))
    return file.read_bytes()


def allowed_points(manifest_path):
    root = manifest_path.parent
    if root.is_symlink() or not root.is_dir():
        raise ValueError('API 快照目录无效')
    manifest = json.loads(regular_bytes(manifest_path))
    allowed = {}
    for entry in manifest['files']:
        relative = entry['path']
        if (not isinstance(relative, str) or '\\' in relative or relative.startswith('/')
                or any(part in ('', '.', '..') for part in relative.split('/'))):
            raise ValueError('API 快照相对路径无效')
        target = root
        for part in relative.split('/'):
            target = target / part
            if target.is_symlink():
                raise ValueError('API 快照不能使用符号链接')
        data = regular_bytes(target)
        if hashlib.sha256(data).hexdigest() != entry['sha256']:
            raise ValueError('API 快照指纹不一致：' + relative)
        # Require an explicit extension-point contract, not a generic business endpoint.
        text = data.decode('utf-8')
        patterns = [
            r'NSExtensionPointIdentifier["\'`]*\s*[:=]\s*["\'`]*(com\.apple\.[A-Za-z0-9.-]+)',
            r'<key>\s*NSExtensionPointIdentifier\s*</key>\s*<string>\s*(com\.apple\.[A-Za-z0-9.-]+)\s*</string>',
        ]
        for pattern in patterns:
            for point in re.findall(pattern, text):
                allowed.setdefault(point, []).append(relative)
    return allowed


def validate(app, metadata, manifest):
    if app.is_symlink() or not app.is_dir() or app.suffix != '.app':
        raise ValueError('--app 必须指向实际构建的主应用 .app 目录')
    expected = json.loads(regular_bytes(metadata))['app']['sku']
    if not isinstance(expected, str) or not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', expected):
        raise ValueError('项目信息 app.sku 缺少有效主 Bundle ID')
    host = plistlib.loads(regular_bytes(app / 'Info.plist'))
    allowed = allowed_points(manifest)
    errors = []
    if host.get('CFBundleIdentifier') != expected:
        errors.append('构建的主应用 Bundle ID 与项目信息 app.sku 不一致')
    if host.get('UIDeviceFamily') != [1]:
        errors.append('主应用 UIDeviceFamily 必须为 [1]，TARGETED_DEVICE_FAMILY 仅允许 1')
    rows = []
    seen = set()
    def walk_error(error):
        raise error
    for directory, dirs, _files in os.walk(app, followlinks=False, onerror=walk_error):
        for name in sorted(dirs):
            extension = Path(directory) / name
            if extension.is_symlink():
                raise ValueError('应用产物内不能通过符号链接隐藏扩展：' + name)
            if not name.endswith('.appex'):
                continue
            info = plistlib.loads(regular_bytes(extension / 'Info.plist'))
            point = info.get('NSExtension', {}).get('NSExtensionPointIdentifier')
            identifier = info.get('CFBundleIdentifier')
            platforms = info.get('CFBundleSupportedPlatforms', [])
            is_ios = point in SUFFIXES or any(p in ('iPhoneOS', 'iPhoneSimulator') for p in platforms)
            if is_ios and info.get('UIDeviceFamily') != [1]:
                errors.append(name + '：iOS 扩展 UIDeviceFamily 必须为 [1]')
            expected_id = expected + SUFFIXES[point] if point in SUFFIXES else None
            if point not in allowed:
                errors.append(name + '：API 快照没有明确支持该扩展类型 ' + str(point))
            if not isinstance(identifier, str) or not identifier.startswith(expected + '.'):
                errors.append(name + '：扩展 Bundle ID 必须从主 Bundle ID 派生')
            if expected_id and identifier != expected_id:
                errors.append(name + '：Bundle ID 必须严格等于 ' + expected_id)
            if identifier in seen:
                errors.append(name + '：扩展 Bundle ID 重复')
            seen.add(identifier)
            if point == 'com.apple.broadcast-services-upload':
                reference = host.get('ScreenTranslationBroadcastBundleIdentifier')
                if reference is not None and reference != expected_id:
                    errors.append('主应用 ScreenTranslationBroadcastBundleIdentifier 引用错误')
            rows.append({'path': str(extension.relative_to(app)), 'extensionPoint': point,
                         'bundleId': identifier, 'expectedBundleId': expected_id,
                         'deviceFamily': info.get('UIDeviceFamily'),
                         'apiDocuments': allowed.get(point, [])})
    return {'version': 1, 'status': 'failed' if errors else 'passed', 'app': str(app),
            'mainBundleId': host.get('CFBundleIdentifier'), 'expectedMainBundleId': expected,
            'mainDeviceFamily': host.get('UIDeviceFamily'),
            'extensions': rows, 'errors': errors}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--metadata', type=Path, default=Path('项目信息.json'))
    parser.add_argument('--api-manifest', type=Path, default=Path('API文档/快照清单.json'))
    parser.add_argument('--output', type=Path, default=Path('Verification/app-extension-validation.json'))
    args = parser.parse_args()
    try:
        report = validate(args.app, args.metadata, args.api_manifest)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, plistlib.InvalidFileException) as error:
        report = {'version': 1, 'status': 'failed', 'errors': [str(error)]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile('w', encoding='utf-8', dir=args.output.parent, delete=False) as file:
            temporary = Path(file.name)
            json.dump(report, file, ensure_ascii=False, indent=2)
            file.write('\n')
        os.replace(temporary, args.output)
    finally:
        if temporary and temporary.exists():
            temporary.unlink()
    print(json.dumps(report, ensure_ascii=False))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
