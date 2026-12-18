#!/usr/bin/env python3
"""Static check for cross-executor callback isolation (AGENTS.md section 16).

The check needs no simulator or device: it inspects Swift sources for code
shapes that can only fail at runtime when a system callback is delivered on a
queue different from the one the closure was inferred to inherit.

Errors (exit 1):
  A. A system permission API called inside a continuation body whose enclosing
     function is not `nonisolated`.
  B. A `@MainActor` type implementing a system delegate callback without
     `nonisolated` and without an explicit hop back to the main actor.

Warnings (exit 0, recorded only):
  C. `@unchecked Sendable` without a justification comment.
  D. Notification/Combine subscription in a `@MainActor` type without a
     guaranteed main-actor hop.
"""
from __future__ import annotations

import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(os.environ.get("RT_CHECK_ROOT", pathlib.Path(__file__).resolve().parent.parent))
SOURCES = ROOT / "Sources"
OUT = ROOT / "Verification" / "logs" / "callback-isolation.json"

PERMISSION_APIS = re.compile(
    r"(SFSpeechRecognizer\.requestAuthorization|requestRecordPermission|"
    r"AVCaptureDevice\.requestAccess|PHPhotoLibrary\.requestAuthorization|"
    r"ATTrackingManager\.requestTrackingAuthorization|"
    r"UNUserNotificationCenter\.current\(\)\.requestAuthorization)"
)
CONTINUATION = re.compile(r"with(?:Checked|Unsafe)Continuation\b")
DELEGATE_PROTOCOLS = {
    "AVCapturePhotoCaptureDelegate": ["photoOutput"],
    "AVCaptureVideoDataOutputSampleBufferDelegate": ["captureOutput"],
    "AVSpeechSynthesizerDelegate": ["speechSynthesizer"],
    "CLLocationManagerDelegate": ["locationManager"],
    "UNUserNotificationCenterDelegate": ["userNotificationCenter"],
    "WKNavigationDelegate": ["webView"],
    "PHPhotoLibraryChangeObserver": ["photoLibraryDidChange"],
}
HOP = re.compile(r"(Task\s*\{\s*@MainActor|Task\s*\(\s*@MainActor|MainActor\.run|MainActor\.assumeIsolated)")
MAIN_ACTOR_TYPE = re.compile(r"@MainActor\s+(?:public\s+|internal\s+|private\s+|fileprivate\s+)?(?:final\s+)?(?:class|struct|actor|enum)\s+(\w+)")
SUBSCRIPTION = re.compile(r"\.onReceive\(|\.sink\s*\{|addObserver\(")
MAIN_HOP_PIPE = re.compile(r"\.receive\(\s*on:\s*\.main\s*\)")


def strip_noise(text: str) -> str:
    """Remove comments and string literals, keeping line structure."""
    out = []
    i, n = 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * text.count("\n", i, j))
            i = j
        elif text[i] == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            j = min(j + 1, n)
            inner = text[i + 1: j - 1] if j - 1 > i else ""
            out.append('"' + "".join("\n" if ch == "\n" else " " for ch in inner) + '"')
            i = j
        else:
            out.append(text[i])
            i += 1
    return "".join(out)


def block_after(text: str, open_index: int) -> int:
    """Return the index just past the brace block starting at/near open_index."""
    depth = 0
    i = open_index
    while i < len(text):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(text)


def enclosing_decl(text: str, index: int) -> str:
    """Return the function/init declaration line enclosing index."""
    line_start = text.rfind("\n", 0, index)
    while line_start > 0:
        line = text[line_start + 1: text.find("\n", line_start + 1)]
        if re.search(r"\b(func|init|subscript)\b", line):
            prev = text.rfind("\n", 0, line_start)
            prefix = text[prev + 1: line_start + 1]
            return prefix + line
        line_start = text.rfind("\n", 0, line_start)
    return ""


def check_file(path: pathlib.Path) -> tuple[list[dict], list[dict]]:
    errors, warnings = [], []
    raw = path.read_text(encoding="utf-8")
    text = strip_noise(raw)

    for match in CONTINUATION.finditer(text):
        rest = text[match.end():]
        brace = rest.find("{")
        if brace < 0:
            continue
        body_end = block_after(rest, brace)
        body = rest[brace: body_end]
        if not PERMISSION_APIS.search(body):
            continue
        decl = enclosing_decl(text, match.start())
        if "nonisolated" not in decl:
            errors.append({
                "file": str(path.relative_to(ROOT)),
                "line": text.count("\n", 0, match.start()) + 1,
                "rule": "permission-continuation-not-nonisolated",
                "detail": "权限 API 的 completion 可能在 TCC 后台队列回调，续接函数必须是 nonisolated",
                "declaration": decl.strip(),
            })

    for match in MAIN_ACTOR_TYPE.finditer(text):
        type_name = match.group(1)
        open_brace = text.find("{", match.end())
        if open_brace < 0:
            continue
        body_end = block_after(text, open_brace)
        header = text[match.end(): open_brace]
        body = text[open_brace: body_end]
        for protocol, methods in DELEGATE_PROTOCOLS.items():
            if protocol not in header:
                continue
            for method in methods:
                for call in re.finditer(r"\bfunc\s+" + re.escape(method) + r"\b", body):
                    fn_open = body.find("{", call.end())
                    if fn_open < 0:
                        continue
                    fn_body = body[fn_open: block_after(body, fn_open)]
                    prefix = body[max(0, call.start() - 60): call.start()]
                    if "nonisolated" in prefix or HOP.search(fn_body):
                        continue
                    errors.append({
                        "file": str(path.relative_to(ROOT)),
                        "line": text.count("\n", 0, open_brace + call.start()) + 1,
                        "rule": "mainactor-delegate-without-hop",
                        "detail": f"{type_name} 以 @MainActor 隔离实现了 {protocol}.{method}，系统可能从非主队列回调",
                        "declaration": body[call.start(): body.find("\n", call.start())].strip(),
                    })

    for match in re.finditer(r"@unchecked\s+Sendable", text):
        context = raw[max(0, match.start() - 220): match.start()]
        if "///" not in context and "//" not in context:
            warnings.append({
                "file": str(path.relative_to(ROOT)),
                "line": text.count("\n", 0, match.start()) + 1,
                "rule": "unchecked-sendable-without-comment",
                "detail": "@unchecked Sendable 需要说明为何共享安全",
            })

    for match in SUBSCRIPTION.finditer(text):
        decl = enclosing_decl(text, match.start())
        window = text[max(0, match.start() - 400): match.start() + 400]
        if (".receive(on: .main)" in window or HOP.search(window)):
            continue
        if ".onReceive(" in match.group(0) and "View" in window:
            continue
        if "NotificationCenter" in text and MAIN_HOP_PIPE.search(window):
            continue
        line_start = text.rfind("\n", 0, match.start()) + 1
        line_end = text.find("\n", match.start())
        line = text[line_start: line_end].strip()
        if "NotificationCenter" in line or "sink" in line or "addObserver" in line:
            warnings.append({
                "file": str(path.relative_to(ROOT)),
                "line": text.count("\n", 0, match.start()) + 1,
                "rule": "subscription-without-main-hop",
                "detail": "订阅回调未声明主执行器切换，若发布方在后台线程可能访问隔离状态",
                "declaration": decl.strip(),
            })
    return errors, warnings


def main() -> int:
    files = sorted(SOURCES.rglob("*.swift"))
    errors: list[dict] = []
    warnings: list[dict] = []
    for path in files:
        file_errors, file_warnings = check_file(path)
        errors.extend(file_errors)
        warnings.extend(file_warnings)

    report = {
        "check": "callback-isolation",
        "standard": "AGENTS.md §16 Swift 并发与回调隔离",
        "files": len(files),
        "status": "failed" if errors else "passed",
        "errors": errors,
        "warnings": warnings,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "errors": len(errors), "warnings": len(warnings), "files": len(files)}, ensure_ascii=False))
    for item in errors:
        print(f"ERROR {item['file']}:{item['line']} {item['rule']} — {item['detail']}")
    for item in warnings:
        print(f"WARN  {item['file']}:{item['line']} {item['rule']} — {item['detail']}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
