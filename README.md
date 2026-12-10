# 翻译软件（Reference_Translator_litao）

一款原生 iOS 多模态翻译应用，界面全部使用简体中文，无需应用账号即可使用。

## 功能概览

- 文本翻译：自动检测语言、语言切换、长文本分片、音译、朗读、AI 译文变体与重新生成
- AI 对话：流式回答、建议词、追问、消息操作、重置、失败重试、每日额度
- AI 能力：语境信息（词典 / 同义词 / 例句 / 语气）、写作工具（语气、长度、纠错、改写）
- 相机翻译：拍照 / 相册导入、四角裁剪、端上 OCR、结果面板与历史落库
- AR 实时翻译：物体 / 文本两种模式，真实设备使用 ARKit，模拟器提供可交互演示
- 语音与对话翻译：系统语音识别、语音合成、免手持 / 手动模式、每日额度与反馈
- 历史、收藏与阅读模式：搜索、多选、侧滑操作、PDF 导出
- 新闻阅读：34 个频道、搜索、频道订阅、文章翻译与语言切换
- 会员中心与订阅：StoreKit 2、周 / 年订阅、恢复购买、全屏订阅页与关闭入口
- 设置：语言、模型、主题、图标、AI 开关、离线语言包、隐私、键盘引导、Siri 快捷指令
- 深链与 App Intents、FaceTime / SharePlay 演练页、独立 watchOS 目标

## 构建

要求：Xcode 15+、XcodeGen。

```bash
xcodegen generate
open Reference_Translator_litao.xcodeproj
```

iOS 模拟器构建：

```bash
xcodebuild -project Reference_Translator_litao.xcodeproj \
  -scheme Reference_Translator_litao \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  CODE_SIGNING_ALLOWED=NO build
```

UI 测试：

```bash
xcodebuild test -project Reference_Translator_litao.xcodeproj \
  -scheme Reference_Translator_litao \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

watchOS 目标（通用设备构建）：

```bash
xcodebuild -project Reference_Translator_litao.xcodeproj \
  -scheme Reference_Translator_litao_Watch \
  -destination 'generic/platform=watchOS' \
  CODE_SIGNING_ALLOWED=NO build
```

## 说明

- 当前构建使用端上演示翻译引擎，不依赖外部翻译服务凭据；生产环境可在 `TranslationEngine` 与 `AIService` 接入自有服务。
- 翻译历史保存在本机，不含账号系统。
- 订阅商品使用项目元数据中的 `com.random.applications.unique.week.ridel` 与 `...year.ridel`，实际价格以 App Store 下发为准。
- 完整验收记录与截图见 `阶段四校验报告.md` 与 `验证截图/`。
