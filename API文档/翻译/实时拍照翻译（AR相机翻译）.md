# 实时拍照翻译（AR 相机翻译）实现文档

# 文档目标

本文用于指导在 iOS 应用中完整实现“实时拍照翻译”：用户把相机对准菜单、路牌、包装或文档，画面稳定后自动截取当前 AR 帧，图片翻译服务返回每个文字块的译文和四点坐标，客户端再把译文纹理贴到对应真实世界平面。用户轻微移动相机观察时，译文应像贴在原物体上一样保持空间稳定；平移约 20 厘米、双击画面或切换目标语言后重新识别。

本文描述的是可交付功能，不是静态 UI 或演示用 2D 浮层。执行本文时必须先阅读目标项目现有的相机页、图片翻译服务、语言模型、会员状态、权限组件、工程配置源和本目录的 `百度图片翻译.md`，再按项目已有分层与命名实现。本文中的类型名和文件名表达职责，可以适配；接口协议字段、坐标转换顺序、捕获时几何快照和并发防乱序规则不得随意省略。

执行结果必须满足以下要求：

1. 修改真实项目并接入现有页面、导航、会员、权限和本地化体系，不新建脱离业务的 Demo。
2. 使用真实相机、真实 ARKit 世界跟踪和真实图片翻译响应，不用模拟文字块、固定假坐标或延时假结果冒充完成。
3. 保留目标项目已有普通拍照翻译和相册翻译能力；AR 模式是新增分支，不能破坏原接口的请求参数和结果页。
4. 完成工程配置、代码、必要测试和编译验证；若受签名、接口环境或无真机限制，仍须完成可执行的静态检查，并明确列出只能在真机验证的项目。
5. 不把参考项目的域名、Bundle ID、会员 SDK 类型、埋点 ID 或内部类型名机械写入其他项目；应复用目标项目的真实配置。

# 功能定义

“实时”在本功能中表示自动触发的周期性场景快照翻译，不表示对 30/60 fps 的每一帧都发起 OCR。完整闭环如下：

```text
ARKit 世界跟踪正常
  → 检测相机连续稳定 0.8 秒
  → 冻结同一个 ARFrame 的图像、相机姿态、投影矩阵、显示变换和特征点
  → 压缩该帧并请求图片翻译，AR 模式请求每块译文、四点坐标和可选贴图
  → 用“实际上传图片”的像素尺寸归一化服务端坐标
  → image pixel → normalized image → captured viewport
  → 用捕获时逆 View-Projection 生成世界射线
  → 解析文字所在平面并求射线与平面的四个交点
  → 创建四边形 Mesh、无光照译文材质和世界 Anchor
  → 小范围移动时 Anchor 保持在原物体上
  → 平移约 20 cm、双击或切换语言后取消旧任务、清除旧 Anchor 并重新识别
```

不得把服务端四点坐标直接当成 SwiftUI/UIKit 屏幕坐标，也不得等网络响应回来后再读取新的相机姿态代替捕获时姿态。两种做法都会造成译文错位或随相机漂移。

# 前提条件与能力边界

1. iOS Target 能导入 `ARKit`、`RealityKit`、`CoreImage`、`UIKit` 和 `simd`。参考实现最低系统为 iOS 16；目标项目可沿用更高版本，但不得无依据降低到依赖 API 不支持的版本。
2. 设备必须支持 `ARWorldTrackingConfiguration`。模拟器、部分旧设备或受限环境不支持时，显示本地化不可用状态，不进入轮询和网络请求。
3. 宿主 Info.plist 必须包含真实、本地化的 `NSCameraUsageDescription`。如果图片翻译代理是 HTTP，还需沿用项目已有 ATS 策略或配置最小范围的域名例外；不要为了一个域名无条件放开全部网络安全限制。
4. 图片翻译服务必须能返回每个文字块的目标文本和至少四个角点。仅有汇总原文、汇总译文或整张贴合图时，无法完成真实空间中的逐块贴合，必须先扩展服务端/客户端协议。
5. 服务端角点必须能明确映射到“实际上传图片”的像素坐标，且统一为左上角原点。若供应商返回其他原点或坐标顺序，应在供应商适配层转换一次，AR 几何层只接收统一协议。
6. AR 模式只选择目标语言，源语言使用图片翻译服务的自动检测。目标语言不能为空、不能是 `auto`，并通过项目现有语言映射器转换为供应商代码。
7. AR 译文是网络图片翻译结果时，断网不能伪装为离线可用；应显示可恢复错误并允许用户重新识别。
8. AR 世界跟踪和空间贴合必须在真机验证。模拟器编译成功只能证明工程结构正确，不能作为功能验收结论。

# 实现功能清单

1. 相机页提供“全部翻译”和“实时翻译”两个互斥模式，默认保持项目当前普通拍照模式。
2. 两种模式共用同一个目标语言；语言列表排除自动检测项。
3. 实时模式铺满 AR 相机画面，顶部显示目标语言与状态，底部保留模式切换；普通模式的快门、相册和手电筒操作区在实时模式下隐藏。
4. 若产品规则把实时 AR 定义为会员能力，非会员切换时保持原模式不变并打开会员页；普通拍照/相册能力是否收费沿用原规则，不擅自修改。
5. 首次进入实时模式后，只有世界跟踪正常且相机连续稳定 0.8 秒才自动识别。
6. 第一次成功触发后，不因普通抖动或单纯旋转连续请求；相机相对上次捕获位置平移达到 0.20 m 时立即重新识别。
7. 双击画面立即清除旧译文并重新识别，不要求用户先移动相机。
8. 切换目标语言立即取消旧语言请求、清除旧 Anchor，并用新语言重新识别。
9. 新请求开始前清除旧 Anchor；旧请求即使晚到也不得重新覆盖新结果。
10. 服务端贴图可用时优先作为文字块纹理；不可用时客户端按原图局部颜色和译文动态生成替代纹理。
11. 译文四边形使用世界 Anchor，能在用户小范围改变观察角度时保持贴合，不是固定在屏幕上的 2D Overlay。
12. 离开页面、切换 Tab、切回普通模式、权限被收回或 AR 视图销毁时，停止 Timer、取消请求、清除对应状态并暂停 ARSession。
13. 从系统设置补授予相机权限后回到前台，AR 会话可自动补启；中途收回权限时立即停会话并显示权限引导。
14. 所有用户可见状态和错误均进入项目本地化体系。

# 强制架构

## 1、职责划分

| 层 | 必须负责 | 不得负责 |
| --- | --- | --- |
| 相机页面/业务控制层 | 模式切换、目标语言、会员拦截、权限弹窗、页面可见性、普通相机与 AR 相机互斥 | 直接计算投影矩阵、解析供应商不稳定 JSON |
| AR 视图协调器 | ARSession、稳定检测、触发策略、捕获几何快照、任务代次、Anchor 生命周期、状态回调 | 保存 API 密钥、构造目标项目之外的导航和订阅逻辑 |
| 图片翻译服务/供应商适配层 | 图片压缩、语言映射、请求、业务错误、响应兼容解析、统一文字块模型 | 使用实时 `ARView` 或 UIKit 屏幕坐标 |
| AR 坐标与平面模块 | 点排序、坐标变换、捕获射线、平面估算、射线平面求交、Mesh 构建 | 发网络请求或读取会员状态 |
| 纹理模块 | 解码供应商块贴图、颜色采样、译文排版、透明/不透明纹理生成 | 决定何时重新翻译 |

建议按职责拆分为以下文件；目标项目已有等价文件时扩展原文件，不重复造同名抽象：

```text
Camera/
  CameraScreen                  # 普通/实时模式集成、状态区、会员与权限
  CameraController              # 原有 AVCapture 普通拍照生命周期
  ARCameraTranslationView       # UIViewRepresentable + Coordinator
  ARTranslationModels           # 统一块模型与上传图模型
  ARTranslationGeometry         # 坐标、平面、交点、Mesh
Services/
  ImageTranslationService       # 普通 paste=1 与 AR paste=2 两条入口
  PermissionService
```

## 2、核心模型

模型可按项目规范重命名，但语义字段必须完整：

```swift
struct ARTranslationPoint: Hashable, Sendable {
    let x: CGFloat
    let y: CGFloat
}

struct ARTranslationBlock: Hashable, Sendable {
    let sourceText: String
    let translatedText: String
    let points: [ARTranslationPoint]   // 统一为上传图片左上角原点像素坐标
    let lineCount: Int?
    let pasteImageData: Data?
}

struct ARImageTranslationPayload {
    let blocks: [ARTranslationBlock]
    let uploadedImageData: Data
    let uploadedImage: CGImage
    let uploadedImagePixelSize: CGSize
}

struct TranslationCaptureContext {
    let uploadedImagePixelSize: CGSize
    let viewportSize: CGSize
    let displayTransform: CGAffineTransform
    let cameraTransform: simd_float4x4
    let viewProjection: simd_float4x4
    let inverseViewProjection: simd_float4x4
    let interfaceOrientation: UIInterfaceOrientation
    let timestamp: TimeInterval
}
```

`uploadedImagePixelSize` 和 `uploadedImage` 必须来自最终编码并真正提交给服务端的 JPEG/PNG，不能使用压缩前 `UIImage.size`。服务端四点坐标属于上传图，尺寸错用会让每个文字块产生稳定但明显的比例偏移。

## 3、基准参数

以下值共同定义参考行为。允许集中到配置结构，但更改时必须说明理由并重新做真机空间贴合验收：

| 项目 | 基准值 | 目的 |
| --- | --- | --- |
| 自动检查周期 | 0.35 秒，主 RunLoop `.common` | 不逐帧做业务判断，同时保证滚动/交互时继续检查 |
| 首次稳定时长 | 0.8 秒 | 减少运动模糊和无效请求 |
| 单周期稳定平移 | 不大于 0.012 m | 判断连续取景是否稳定 |
| 单周期稳定旋转 | 不大于 1.5° | 判断连续取景是否稳定 |
| 重新识别位移 | 0.20 m | 避免轻微抖动反复请求 |
| 初始最长图片边 | 1280 px | 控制上传耗时和服务端负担 |
| 最大上传体积 | 512 KiB | 降低代理超时概率 |
| JPEG 初始/最低质量 | 0.9 / 0.1，每次降低 0.1 | 优先保留分辨率 |
| 质量到底后的缩放 | 最长边乘 0.9 | 继续拟合体积上限 |
| 压缩最大尝试 | 16 次 | 防止无界循环 |
| 请求与资源超时 | 60 秒 | 与参考代理链路一致；目标项目有统一值时沿用 |
| 透视裁剪距离 | near 0.001 m / far 100 m | 构造捕获时投影矩阵 |
| 特征点有效距离 | 0.12～8 m | 排除过近/过远异常点 |
| 固定深度兜底 | 0.5 m | 无平面与可靠特征点时仍可展示 |
| Mesh 防闪偏移 | 朝捕获相机方向 0.001 m | 减少与真实/估算平面 Z-fighting |
| 回退纹理高度 | 256 px | 兼顾清晰度和资源消耗 |
| 回退纹理宽度 | 96～2048 px | 覆盖窄竖排到长横排文字块 |
| 文字块宽高比 | 0.25～12 | 避免异常坐标生成极端纹理 |

# 页面集成与相机会话互斥

## 1、模式 UI

相机页维护内部模式枚举，例如 `.all` 与 `.realtime`：

- `.all`：沿用原有 `AVCaptureSession` 预览、取景框、扫描 Loading、快门、相册、手电筒和结果页。
- `.realtime`：只创建 `ARView`，顶部显示目标语言和实时状态，底部显示模式分段控件。
- 两种模式都保留页面统一的权限弹窗、会员页和 Toast 容器。
- 状态初始文案为“保持稳定，自动识别并贴合译文；双击重新识别”。
- 目标语言切换通过现有语言 Sheet/Menu 完成，列表过滤 `auto`。

实时模式的会员拦截发生在 Picker/Segmented Control 的 selection setter 中：先触觉反馈，再检查会员；校验失败只打开会员页，不修改 selection。不得先切换到 AR 模式再异步弹会员页，否则非会员会短暂启动相机与网络请求。

## 2、普通相机与 AR 相机不得并行

`AVCaptureSession` 和 `ARSession` 会竞争同一摄像头。模式切换必须遵守以下时序：

```text
普通 → 实时
  重置实时状态
  暂不创建 ARView
  在普通相机的串行 sessionQueue 调用 stopRunning()
  stop 完成回主线程
  再确认页面仍可见且模式仍为实时
  创建 ARView

实时 → 普通
  先让 SwiftUI 移除 ARView，使 dismantle 暂停 ARSession
  再启动普通 AVCaptureSession
```

普通相机服务的 `stop` 应支持 completion，并保证 completion 只在 `stopRunning()` 和手电筒关闭完成后回到主线程。不要使用固定 `asyncAfter` 猜测相机释放时间。

异步请求相机权限时还要维护“是否仍应启动普通相机”的标记：授权回调回来后再次确认当前仍是普通模式且页面可见，避免用户已切到 AR 后又启动 `AVCaptureSession`。

## 3、页面生命周期

- `onAppear`：标记页面可见；普通模式启动原会话，实时模式重置状态后创建 ARView。
- `onDisappear`：先标记不可见，阻止任何进行中的普通图片翻译在后台 Push 结果页；销毁实时视图并停止普通相机。
- 模式切换 completion、权限回调、图片翻译回调都必须再次校验页面可见性和当前模式。
- AR `dismantleUIView` 必须停止自动检查 Timer、增加请求代次并取消任务、暂停 ARSession。

# 权限、设备支持与前后台恢复

1. 相机权限只在用户进入相机功能或主动切换到需要相机的模式时请求。`.notDetermined` 使用系统请求；`.denied`/`.restricted` 使用项目统一权限弹窗引导“去设置/取消”。
2. 创建 ARSession 前再次检查 `AVCaptureDevice.authorizationStatus(for: .video) == .authorized`。未授权时不得调用 `session.run`、启动 Timer 或显示“正在识别”。
3. AR 协调器向宿主暴露 `onPermissionDenied`，宿主据此展示统一权限弹窗；状态同时显示“无相机权限，请在系统设置中开启相机权限”。
4. 监听 `UIApplication.didBecomeActiveNotification`：
   - 会话运行时发现权限已收回：取消翻译、清 Anchor、暂停 Session、标记未运行并提示权限；
   - 会话未运行但权限已授权：重新配置并启动 ARSession 和 Timer。
5. 销毁协调器时移除通知监听，避免页面反复进入后叠加回调。
6. 先检查 `ARWorldTrackingConfiguration.isSupported`。不支持时显示“当前设备不支持 AR 相机”，保持黑色/项目规定的占位背景，不发请求。

# ARSession 配置

使用 `ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)`，由业务显式配置：

```swift
let configuration = ARWorldTrackingConfiguration()
configuration.worldAlignment = .gravity
configuration.planeDetection = [.horizontal, .vertical]
if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
    configuration.sceneReconstruction = .mesh
}
arView.session.run(
    configuration,
    options: [.resetTracking, .removeExistingAnchors]
)
```

`UIViewRepresentable.Coordinator` 应标记为 `@MainActor`，ARView、RealityKit Scene、SwiftUI Binding 和状态文案只在主线程更新。图片重绘/压缩放后台任务，网络调用使用异步 API；响应最终回到主 Actor 后再做 Scene 变更。

只有 `currentFrame` 存在、Viewport 宽高有效且 `frame.camera.trackingState == .normal` 时才允许稳定检测、立即重识别和图像捕获。`.limited` 或 `.notAvailable` 时保留当前提示或按项目设计显示“请缓慢移动设备”，不得在不可靠姿态下生成新 Anchor。

双击手势添加到 `ARView`，要求两次点击。它只负责触发“取消旧代次 → 清 Anchor → 立即重识别”，不要与普通相机的单击对焦手势混用。

# 自动识别状态机与防乱序

## 1、必要状态

AR 协调器至少维护：

```text
timer
translationTask
anchors[]
lastObservedCameraTransform
stableSince
stableReferenceCameraTransform
lastCapturedCameraTransform
immediateTranslationPending
translationGeneration
sessionRunning
targetCode
```

## 2、首次稳定检测

每 0.35 秒读取当前相机 Transform：

1. 保存本周期 Transform，并取得上周期 `lastObservedCameraTransform`。
2. 若正在等待立即识别，尝试执行立即识别后结束本周期。
3. 若已经有 `lastCapturedCameraTransform`，只检查与它的平移距离；小于 0.20 m 时清空稳定计时并返回，达到阈值时进入重新识别。
4. 没有上次捕获时，如果翻译任务仍在运行，清空稳定计时并返回。
5. 比较连续两次 Transform：平移不大于 0.012 m，且相机朝向夹角不大于 1.5°，才开始/继续稳定计时。
6. 同时比较当前 Transform 与稳定期参考 Transform；超阈值则从当前时刻重新计时。
7. 连续达到 0.8 秒后冻结当前帧并发起请求；只有捕获成功才写入 `lastCapturedCameraTransform`。

稳定旋转角可通过相机前向向量点积计算：对 `-transform.forward` 归一化，点积 Clamp 到 `[-1, 1]` 后 `acos`。重新识别阈值只按三维平移距离判断，避免用户站在同一点轻微转动时持续消耗接口。

## 3、立即重新识别

以下事件共用一个 `restartTranslation(status:)`：

- 相机相对上次捕获位置平移达到 0.20 m；
- 用户双击；
- 目标语言变化。

统一动作顺序：

1. 再次校验相机权限；未授权只显示权限状态，不显示虚假的“正在识别”。
2. `translationGeneration &+= 1`，取消并清空当前 Task。
3. 移除所有旧 Anchor。
4. 清空上次捕获、稳定计时和稳定参考；把当前相机 Transform 记为最近观察值。
5. 设置 `immediateTranslationPending = true` 并更新对应状态。
6. 如果当前帧、跟踪态和 Viewport 已就绪，立刻捕获；否则由下一个 0.35 秒周期继续尝试。

## 4、旧请求不得覆盖新请求

每次创建翻译任务时快照 `requestGeneration` 和 `requestTargetCode`。响应回来后同时检查：

- Task 未取消；
- 当前 `translationGeneration == requestGeneration`；
- AR 视图仍存在。

`defer` 只有在代次仍匹配时才能把共享 `translationTask` 置空。只调用 `Task.cancel()` 不够，因为 URLSession、第三方 SDK 或代理回调可能在取消后仍返回；必须用代次做第二层 latest-wins 防护。

# 捕获同一 ARFrame 的图像与几何

## 1、FrozenCapture

发请求前一次性冻结以下内容，之后不得混入新帧数据：

- `sourceImage`：由 `ARFrame.capturedImage` 的 `CVPixelBuffer` 转为 `CIImage`，再由复用的 `CIContext(options: [.cacheIntermediates: false])` 生成 `CGImage/UIImage`；
- `viewportSize`：捕获时 `ARView.bounds.size`；
- `interfaceOrientation`：优先读取当前 `UIWindowScene` 的有效方向；
- `displayTransform`：`frame.displayTransform(for: orientation, viewportSize:)`；
- `cameraTransform`：`frame.camera.transform`；
- `viewProjection`：捕获时 Projection × View；
- `timestamp`；
- `rawFeaturePoints`；
- 取景中心在捕获时解析出的平面兜底。

投影矩阵按捕获方向和 Viewport 构造：

```swift
let projection = frame.camera.projectionMatrix(
    for: orientation,
    viewportSize: viewportSize,
    zNear: 0.001,
    zFar: 100
)
let viewProjection = projection * frame.camera.viewMatrix(for: orientation)
```

图片压缩会在服务层发生，因此 FrozenCapture 暂时只保存原始 `CGImage`；收到服务层返回的实际上传像素尺寸后再构造最终 `TranslationCaptureContext`。均匀缩放不改变归一化位置，但使用错误的宽高基准会改变结果。

## 2、捕获时中心平面

网络往返期间用户可能移动。发请求前用取景中心依次尝试：

1. `.existingPlaneGeometry`；
2. `.existingPlaneInfinite`；
3. `.estimatedPlane`。

命中结果只取世界位置；平面法线设为从命中点朝向捕获相机的单位向量，保证后续纹理面向用户。该平面与捕获上下文一起冻结，作为所有块都无法获得更精确平面时的共享兜底。

# AR 图片翻译服务

## 1、与普通图片翻译隔离

先复用 `百度图片翻译.md` 中已有的凭证、安全、语言映射、错误解析和上传约束，再检查目标项目实际使用的是百度直连接口还是业务代理。不得把两套协议的签名、Content-Type 和 JSON 字段拼在同一个请求里。

普通拍照翻译继续使用原入口和原参数，例如 `paste = 1` 返回分段结果/整图贴合图。AR 新增独立入口，例如：

```swift
func translateForAR(image: UIImage, targetCode: String) async throws
    -> ARImageTranslationPayload
```

参考项目通过业务代理转发百度 AIT 图片翻译，请求语义如下；域名必须来自目标项目配置：

```json
{
  "addr": "https://fanyi-api.baidu.com/ait/api/picture/translate",
  "method": "POST",
  "contentType": "application/json",
  "bodyJson": {
    "from": "auto",
    "to": "<映射后的供应商目标语言代码>",
    "content": "<压缩图片 Base64>",
    "paste": 2,
    "view_type": 1,
    "model_type": "nmt",
    "need_intervene": 0
  }
}
```

如果目标项目使用直连 V1 multipart 接口，应按 `百度图片翻译.md` 完成动态凭证和签名，并先确认该服务真实返回 AR 所需的逐块四点与贴图字段；不能只把 `paste` 从 1 改成 2 就假设协议等价。无法取得逐块坐标时应明确报告服务能力阻塞，不得伪造坐标。

## 2、上传图片准备

压缩和重绘放到 `Task.detached(priority: .userInitiated)` 或项目现有后台图片队列，避免阻塞主线程和 AR 渲染：

1. 先按最长边等比缩小到不超过 1280 px，Renderer `scale = 1`，消除 `UIImage.scale` 对像素尺寸的干扰。
2. 从 JPEG quality 0.9 开始编码；大于 512 KiB 时每次降低 0.1，最低到 0.1。
3. 质量已到最低仍超限时，把当前最长边乘 0.9，质量恢复 0.9 后继续。
4. 总尝试不超过 16 次；仍失败时返回本地化“图片过大”错误。
5. 从最终压缩 Data 重新解码出 `CGImage`，返回 Data、CGImage 和真实 pixelSize 三者。

不要只返回压缩 Data，再在 AR 层继续使用原 `UIImage.size`。也不要在日志打印 Base64 图片、凭证、完整代理响应或可能包含用户拍摄内容的数据。

## 3、响应兼容与统一块协议

如果项目代理存在历史兼容格式，可依次支持：

- 响应体本身是 Base64 编码 JSON；
- JSON 字符串包裹的 Base64；
- 纯 JSON。

先验证代理层 `code/msg`，再归一化 `data` 为对象并验证百度 `error_code/error_msg`；两层错误码都兼容 JSON Number 与数字字符串。内容数组可兼容以下路径：

```text
data.content
data.contents
content
contents
```

每项至少解析：

| 统一字段 | 可兼容供应商字段 | 规则 |
| --- | --- | --- |
| 原文 | `src` | 可为空，仅用于诊断/扩展展示 |
| 译文 | `dst` | Trim 后不能为空 |
| 四点 | `points` / `point` | 至少四点，只取前四点进入后续排序 |
| 行数 | `line_count` / `lineCount` | 可选，无法解析时用 1 |
| 块贴图 | `paste_img` / `pasteImg` | 可选 Base64/Data URI |

四点解析至少兼容：

```json
[[12, 34], [120, 35], [121, 68], [11, 67]]
```

```json
[{"x": 12, "y": 34}, {"x": 120, "y": 35}, {"x": 121, "y": 68}, {"x": 11, "y": 67}]
```

以及上述数组被编码为 JSON 字符串的情况。数字兼容 JSON Number 与数字字符串。贴图 Base64 解码前去掉 `data:image/...;base64,` 前缀，并允许 URL percent decoding；解码失败只走客户端纹理回退，不应让整个响应失败。

过滤掉译文为空或有效点少于四个的块。最终没有有效块时返回统一空结果错误，不进入 AR Mesh 构建。

# 二维图片坐标转换到捕获视图

## 1、四点排序

供应商可能不保证角点起始位置。对前四个点执行：

1. 先保留图片点与映射后视图点的一一对应关系。
2. 求视图点中心，按 `atan2(y - center.y, x - center.x)` 环绕排序。
3. 用有向面积统一顺/逆时针方向。
4. 以 `x + y` 最小、必要时 `y` 更小的点作为左上角，循环旋转数组。
5. 映射后四边形绝对面积不大于 1 pt² 时视为退化，丢弃该块。

最终必须稳定得到 `[topLeft, topRight, bottomRight, bottomLeft]` 语义顺序，并同步重排原图片点，供颜色采样与纹理 UV 使用。

## 2、图片点到 Viewport

对每个上传图片像素点按固定顺序转换：

```swift
let normalized = CGPoint(
    x: point.x / uploadedImagePixelSize.width,
    y: point.y / uploadedImagePixelSize.height
)
let viewportNormalized = normalized.applying(capturedDisplayTransform)
let viewPoint = CGPoint(
    x: viewportNormalized.x * capturedViewportSize.width,
    y: viewportNormalized.y * capturedViewportSize.height
)
```

不要手工额外交换宽高、旋转 90° 或上下翻转来“修”某台设备。方向应由捕获时 `displayTransform` 统一处理；若供应商坐标原点不同，应在服务适配层规范化后再进入这里。

## 3、捕获 Viewport 点到世界射线

把 UIKit 左上角坐标转为 NDC：

```text
xNDC = viewX / viewportWidth * 2 - 1
yNDC = 1 - viewY / viewportHeight * 2
devicePoint = (xNDC, yNDC, 1, 1)
```

用捕获时 `inverseViewProjection` 反投影，除以齐次坐标 `w` 得到世界远点；射线原点使用捕获时 `cameraTransform.translation`，方向是 `normalize(farPoint - origin)`。`w` 或方向长度接近零时丢弃该点。

# 平面解析与三维四边形

## 1、每块平面优先级

网络结果回来后，对每个块使用“捕获时四点射线”向仍在同一世界坐标系中的 ARSession 发起 `.estimatedPlane` Raycast。命中后用命中点和捕获相机位置构造朝向相机的平面。

每块最终平面优先级为：

```text
该文字块捕获射线的 ARSession Raycast 平面
  → 捕获时取景中心命中的共享平面
  → 捕获时 rawFeaturePoints 估算的共享平面
  → 捕获射线前方 0.5 m 固定深度平面
```

先解析每块平面可以让不同深度的招牌分别贴合；共享平面用于同一纸面/墙面上的多数文字；固定深度只作为最后可用性兜底。

## 2、特征点深度估算

将捕获时 `rawFeaturePoints` 用捕获时 `viewProjection` 投影回 Viewport，只保留：

- `clip.w > 0`；
- NDC x/y 约在 `[-1.15, 1.15]`；
- 与捕获相机距离 0.12～8 m。

围绕目标区域外扩：横向至少 48 pt 或宽度的 25%，纵向至少 48 pt 或高度的 50%。区域内少于 3 点时，改取目标中心附近、距离不超过 `max(120 pt, min(viewportWidth, viewportHeight) × 0.28)` 的最近 32 点。

对候选深度取中位数，只保留与中位数差不超过 `max(0.05 m, median × 0.12)` 的内点；至少 3 个内点才可信。最终深度取内点中位数，平面点为中心射线 `origin + direction × depth`，法线为 `-direction`。

## 3、射线平面求交

四个 Viewport 点分别生成捕获世界射线。对平面 `point/normal`：

```text
denominator = dot(ray.direction, plane.normal)
distance = dot(plane.point - ray.origin, plane.normal) / denominator
worldPoint = ray.origin + ray.direction * distance
```

`abs(denominator)` 太小或 `distance <= 0` 时该块失败。只有四个交点都有效才创建 Mesh，禁止用部分有效点拼凑畸形四边形。

# 译文纹理与 RealityKit Mesh

## 1、供应商块贴图优先

块内 `paste_img/pasteImg` 能解码为图片时直接使用。参考百度代理返回的块贴图方向需要把 UV 旋转 90° 顺时针；把该行为封装成供应商适配配置或明确布尔值，不要对所有未来供应商一概旋转。

若供应商只返回整图 `pasteImg`，不能把整图重复铺到每一个文字块；必须使用逐块贴图或客户端文字纹理。

## 2、客户端纹理回退

逐块贴图缺失时，从“实际上传的 CGImage”采样并绘制译文：

1. 四点包围盒中心 50% 区域的平均色作为原文字色参考。
2. 以四个角点为中心，各取边长 `max(2, min(32, min(width, height) × 0.12))` 的小区域，四角平均色作为背景色。
3. Core Image 使用底部原点，服务坐标是顶部原点；调用 `CIAreaAverage` 前将采样 Rect 的 y 转为 `imageHeight - rect.maxY`。
4. 采样失败时背景用白色，文字用黑色；只有文字采样失败时，按背景相对亮度 `0.2126R + 0.7152G + 0.0722B > 0.55` 选择黑/白对比色。
5. 四边形宽度取上下边平均，高度取左右边平均，宽高比 Clamp 到 0.25～12。
6. 纹理高 256 px，宽为 `height × aspectRatio` 并 Clamp 到 96～2048 px；使用 4% 内边距、居中、多行换行。
7. 初始字号为 `min(256 × 0.62 / max(sourceLineCount, 1), 150)`，每次减 2，最小 10，直到译文落入可绘制 Rect。

颜色采样是视觉兜底，不保证能消除复杂纹理背景。不得因此跳过供应商逐块贴图的优先路径。

## 3、四边形 Mesh

对四个世界点：

1. 求中心点并把顶点转换成 Anchor 局部坐标。
2. 每个局部顶点朝捕获相机方向偏移 0.001 m，减少 Z-fighting。
3. 使用 `MeshDescriptor` 写入四个任意位置顶点与四个 UV。点顺序为 `[左上, 右上, 右下, 左下]` 时，客户端绘制纹理的 UV 为 `[(0,1), (1,1), (1,0), (0,0)]`；参考百度逐块贴图需要顺时针旋转时使用 `[(0,0), (0,1), (1,1), (1,0)]`。
4. 计算前三点叉积；法线朝向捕获相机时三角形索引用 `[0,1,2, 0,2,3]`，否则用 `[0,2,1, 0,3,2]`，确保正面可见。
5. 创建纹理前先把 `UIImage` 按 `image.size × image.scale` 重绘到 `scale = 1` 的像素画布，消除图片 scale/orientation 元数据差异；再从标准化 `CGImage` 生成 `TextureResource`。材质使用 `UnlitMaterial`，避免环境光让文字忽明忽暗。
6. 材质启用透明混合；Anchor 使用世界 Transform 放在中心点。
7. 把 Anchor 加入场景并登记到协调器数组，所有重新识别和退出路径从父节点移除并清空数组。

# 捕获与响应之间的一致性校验

收到网络结果、创建任何 Anchor 之前，比较当前 `ARView.bounds` 和捕获时 Viewport，宽高差都必须小于 0.5 pt，当前界面方向也必须与捕获方向相同。不满足时丢弃本次贴合结果，清空上次捕获与稳定计时，让新 Viewport 再稳定 0.8 秒后捕获；不要把这种情况显示成“没有识别到文字”。

该校验覆盖网络请求期间旋转设备、Split View/窗口尺寸变化和安全区重排。不得用新 Viewport 强行套旧 `displayTransform`；那会生成看似有结果但整体错位的译文。

# 状态文案与交互反馈

至少提供以下本地化状态；可以按目标项目文风微调，但语义和触发时机要一致：

| 场景 | 状态文案 |
| --- | --- |
| 实时模式初始 | 保持稳定，自动识别并贴合译文；双击重新识别 |
| 不支持 AR | 当前设备不支持 AR 相机 |
| 切换目标语言 | 已切换目标语言，正在重新识别… |
| 双击 | 已清空，正在重新识别… |
| 平移达到阈值 | 相机已移动约 20 厘米，正在重新识别… |
| 无相机权限 | 无相机权限，请在系统设置中开启相机权限 |
| 捕获失败 | 无法捕获当前 AR 画面 |
| 请求中 | 正在识别并翻译… |
| 成功 | 已贴合 %d 个译文；移动约 20 厘米或双击后重新识别 |
| 无有效区域 | 未找到可贴合的译文区域 |
| 失败 | AR 翻译失败：<本地化错误> |

状态区应在暗色相机画面上保持可读，例如白字、半透明黑底、支持多行并避开语言选择器。模式控件、语言按钮、权限按钮和状态变化应具备 VoiceOver 标签/Value；不要只用颜色表达成功或失败。

# 错误处理与资源清理

| 场景 | 处理方式 | 是否发请求/继续 |
| --- | --- | --- |
| 非会员尝试实时模式 | 保持普通模式，打开会员页 | 否 |
| 权限未决定 | 用户动作后请求系统权限 | 授权后继续 |
| 权限拒绝/中途收回 | 取消任务、清 Anchor、暂停 Session、显示设置引导 | 否，授权后补启 |
| 设备不支持 AR | 显示不可用状态 | 否 |
| Tracking 非 normal | 暂停触发，等待恢复 | 不创建新请求 |
| 当前帧转图失败 | 显示捕获失败 | 等待用户双击/再次稳定 |
| 图片过大无法拟合 | 显示本地化错误 | 可重新识别 |
| 网络/代理/百度业务失败 | 显示供应商无敏感信息的本地化错误 | 可重新识别 |
| 有响应但无有效块 | 显示无可贴合区域 | 可移动/双击 |
| 单块坐标或平面失败 | 跳过该块，其余块继续 | 是 |
| 单块贴图失败 | 改用客户端文字纹理 | 是 |
| 响应时方向/Viewport 已变 | 整批丢弃，不展示错位结果 | 下一有效捕获重试 |
| 旧代次晚到 | 静默丢弃 | 当前代次继续 |
| 离开页面/切换模式 | 停 Timer、取消任务、暂停 Session、清状态 | 否 |

清理方法必须幂等。重复调用 `stopAutomaticTranslation`、`cancelTranslation`、`removeAllAnchors` 或 `session.pause()` 不应崩溃，也不能让旧任务把共享 Task 清空。

# 会员、统计与隐私

1. 会员判断复用项目统一订阅状态，不在 AR 模块初始化第二套订阅 SDK。
2. 若项目已有相机翻译用量统计，只在一次 AR 请求得到至少一个有效贴合块后计成功；取消、旧代次和空块不计成功。具体计费/次数规则以目标项目 PRD 为准。
3. 埋点复用项目现有门面。至少可区分实时模式尝试、实际进入、请求成功/失败、双击重试、位移重试和权限失败；没有已分配事件 ID 时不要自造与其他文档冲突的编号。
4. 日志只记录状态码、耗时、压缩后尺寸/字节数、有效块数、贴图数和错误阶段。禁止记录图片 Base64、完整 OCR 文本、完整响应、动态凭证或用户拍摄画面。
5. 捕获图与译文默认只保存在本次内存和请求链路中；除非产品明确要求，不写相册、不进入历史记录、不做隐式持久化。

# 工程接入要求

1. 在工程真实配置源中加入新 Swift 文件并确保所有对应宿主 Target 编译；如果项目使用 XcodeGen/Tuist，修改 `project.yml`/Manifest 后重新生成，不只手改 `.pbxproj`。
2. 保留所有现有 Target、Build Setting、签名、Entitlement、Info.plist 字段和依赖；只追加缺失项。
3. Framework 使用系统 SDK，不需要为 ARKit/RealityKit 引入第三方 Pod。若工程显式维护 Link Binary 列表，确认宿主已链接对应系统 Framework。
4. `NSCameraUsageDescription` 必须出现在每个能进入相机页的宿主变体中，扩展 Target 不需要无关的相机权限。
5. 网络域名、接口地址和语言映射从目标项目统一配置读取，源码中不出现参考项目固定 IP。
6. 所有 UI 状态加入项目现有本地化文件；至少验证基础语言和英文，格式化成功文案使用项目安全的本地化格式化方式。

可按项目目录调整以下静态核对命令：

```bash
rg -n 'NSCameraUsageDescription|ARKit|RealityKit|ARWorldTrackingConfiguration' \
  . --glob '*.swift' --glob '*.plist' --glob '*.yml' --glob 'project.pbxproj'

rg -n 'ARCameraTranslation|ARTranslationGeometry|ARTranslationModels' \
  . --glob '*.swift' --glob '*.yml' --glob 'project.pbxproj'
```

# 实施顺序

1. 阅读仓库规范和项目配置，定位相机页、相机服务、图片翻译服务、语言模型、会员/权限/Toast/本地化组件以及真实构建 Scheme。
2. 确认当前图片翻译接口是否能返回逐块 `dst + 4 points`；先用脱敏响应样本写解析测试。能力不足时先完成服务端协议或明确阻塞。
3. 扩展图片上传结果，确保返回实际上传 Data、CGImage、pixelSize；新增 AR 独立请求入口并保持普通入口回归通过。
4. 实现纯计算的点排序、图片到 Viewport、捕获射线、平面估算、射线求交和 Mesh 数据准备；能不依赖相机的部分先写单元测试。
5. 实现 AR `UIViewRepresentable` 与协调器，包括权限、Session、Timer、稳定检测、FrozenCapture、任务代次和 Anchor 清理。
6. 实现供应商块贴图与客户端纹理回退。
7. 将 AR 视图接入现有相机页，完成模式 UI、会员拦截、目标语言共享和双相机会话严格切换。
8. 补齐本地化、可访问性、统计与隐私日志。
9. 编译目标项目所有相关宿主 Scheme，再做真机空间贴合和异常场景验收。

# 验收标准

## 1、静态与编译验收

1. AR 模型、几何、视图和图片翻译服务都被正确加入实际宿主 Target；没有只存在磁盘但未参与编译的文件。
2. 宿主包含相机用途说明，源码无参考项目固定域名、凭证和 Bundle ID。
3. 普通图片翻译请求仍使用原协议；AR 请求使用独立入口和逐块协议。
4. 模拟器至少完成编译；AR 不支持时有明确 UI，不因强制解包或无相机崩溃。
5. 对应 iPhoneOS SDK 编译通过，没有 Swift 并发隔离、`Sendable`、RealityKit Mesh 或 Extension API 错误。
6. 项目有 Test/Copy 等宿主变体时，逐一检查 Info.plist、源码 Target Membership 和接口配置，不跨环境引用。

## 2、纯逻辑验收

1. 四点输入从任意起点、顺时针/逆时针和数字字符串形式都能稳定排序；少于四点和退化四边形被过滤。
2. 已知上传图尺寸、Display Transform 和 Viewport 的坐标映射结果符合预期；压缩前后等比缩放不会改变屏幕位置。
3. 射线平面求交覆盖正常、近似平行、交点在相机后方和缺少任一点场景。
4. 特征点估算覆盖足够内点、离群深度、区域点不足和完全无点；兜底深度明确为 0.5 m。
5. 压缩覆盖原图已满足、仅降质量、质量到底后缩尺寸、超过尝试上限和最终 CGImage 解码失败。
6. 响应解析覆盖 Base64/纯 JSON、嵌套/根 content、Number/String 坐标、Data URI、贴图损坏、业务错误和空结果。
7. 连续稳定不足 0.8 秒不触发；满足后只触发一次；小于 20 cm 不重试，达到阈值只创建一个新代次。
8. 双击与语言切换能立即触发；旧请求在新请求之后返回也不能添加 Anchor 或改写状态。
9. 方向或 Viewport 在请求期间变化时整批拒绝，不能生成错位 Mesh。

## 3、真机场景验收

至少使用一台支持 ARWorldTracking 的真机，覆盖横向菜单、竖向路牌、多块文字、斜视角纸张和不同深度的多个物体：

- 首次保持稳定约 0.8 秒后自动出现真实译文，无需点击快门；
- 小范围左右移动和改变观察角度时，译文留在原文字所在物理位置，不跟随屏幕漂移；
- 平移未达到约 20 cm 时不反复请求，达到后旧译文立即清除并重新识别；
- 双击后不要求移动即可重新识别；
- 切换目标语言后不会短暂恢复旧语言结果；
- 长译文正确缩小和换行，横排/竖排、中文/英文/日文及一种 RTL 语言不镜像、不倒置；
- 供应商有块贴图和无块贴图两条路径都能展示；
- 旋转设备或窗口变化期间没有旧坐标贴到新 Viewport；
- 快速切换普通/实时模式不少于 10 次，不出现黑屏卡死、`Camera already in use`、手电筒残留或重复 Session；
- 拒绝权限、去设置补授权、运行中收回权限都符合状态和恢复规则；无权限时双击不会显示虚假的重新识别；
- 弱网、超时、断网、百度业务错误、空文字画面都能恢复，不崩溃、不无限请求；
- 非会员无法进入付费实时模式，关闭会员页后仍保持原模式；
- 切换 Tab 或退出页面后没有继续发请求、残留 Timer、后台状态更新或延迟导航。

# 完成定义

只有同时满足以下条件才可宣布完成：

1. 真实相机页已接入模式切换，不是独立 Demo；
2. 图片翻译响应来自真实服务并包含逐块坐标；
3. 坐标使用实际上传图尺寸和捕获时矩阵转换；
4. 译文使用 RealityKit 世界 Anchor 空间贴合；
5. 稳定触发、20 cm 重试、双击、语言切换和 latest-wins 均生效；
6. 普通与 AR 相机会话严格互斥；
7. 权限、会员、生命周期、本地化和错误恢复已接入；
8. 相关 Scheme 编译通过，并完成至少一轮真机空间贴合验收。

# 易错点

1. 把 AR 实时翻译做成屏幕固定 `ZStack` 文本框，只能“盖住”原文，无法随观察角度保持在真实物体上，功能不通过。
2. 对每个 ARFrame 发网络请求会导致费用、发热、乱序和闪烁；必须使用稳定检测与位移阈值。
3. 用压缩前尺寸归一化服务端坐标，会产生系统性比例错位；必须返回并使用最终上传图 pixelSize。
4. 用响应时相机 Transform 或当前 Viewport 代替 FrozenCapture，会把两个时刻的几何混合，网络越慢漂移越明显。
5. 只取消 Task 不校验 generation，旧语言/旧位置结果仍可能晚到并重新贴回场景。
6. `AVCaptureSession` 尚未完全停止就创建 ARSession，常出现黑屏或相机占用；必须等待串行队列 completion。
7. 看到服务端四点就假定已有固定顺序，容易出现交叉三角形、镜像和 90° 旋转；必须排序、统一绕序并单独处理供应商贴图 UV。
8. 只依赖单次 Raycast，纹理在无已检测平面环境会完全不显示；必须保留捕获平面、特征点深度和固定距离多级兜底。
9. 把供应商整张贴合图当成每块纹理，会在每个四边形重复整图；只能使用逐块贴图或客户端绘制。
10. 权限已收回仍更新“正在识别”，会产生明显假状态；所有重试入口都要先校验权限。
11. 页面退出只暂停 Session、不停 Timer/任务/通知观察，会造成后台请求、状态泄漏和重复回调。
12. 在模拟器看到编译通过就宣布 AR 完成，无法证明世界跟踪、方向、平面和空间稳定性，必须补真机验收。
