platform :ios, '16.0'

target 'Reference_Translator_litao' do
  use_frameworks!

  # 指定方案：Google ML Kit 端侧离线翻译
  pod 'GoogleMLKit/Translate', '8.0.0'
  # 接口文档指定的响应 AES-CBC 解密依赖
  pod 'CryptoSwift', '1.8.4'
  # 图文问答图片上传（阿里云 OSS 指定 SDK）
  pod 'AliyunOSSiOS', '~> 2.10.19'

  target 'Reference_Translator_litaoTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
      config.build_settings['SWIFT_VERSION'] = '5.0'
    end
  end
end
