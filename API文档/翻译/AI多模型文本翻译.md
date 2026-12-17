# AI多模型文本翻译接入文档

## 文档定位

本文档用于接入 `API文档/AI多模型智能翻译.md` 对应的文本翻译接口，目标是把原始接口说明整理为统一、易执行的接入格式，便于 Swift / iOS 项目直接实现。

适用范围：

- 支持 AI 多模型文本翻译的页面或功能
- 需要自动检测源语言的文本翻译场景
- 需要在多语言列表中选择源语言和目标语言的场景

---

## 接入流程总览

1. 提交文本翻译任务
2. 解析响应并展示结果
3. 按当前项目适配参考实现
4. 核对接入注意事项
5. 确认依赖库
6. 完成接入实施与验收清单

---

## 1. 提交文本翻译任务

### 接口信息

| 项目 | 内容 |
| --- | --- |
| **请求方式** | `POST` |
| **接口地址** | `${API接口域名}:8089/ai/trans` |
| **举例完整URL** | `http://47.237.69.104:8089/ai/trans?guid={guid}&bid={bid}` |
| **特点** | 支持自动检测语言，适合高质量 AI 文本翻译 |

### 请求参数

| 参数名 | 类型 | 必填 | 说明 | 备注 |
| --- | --- | --- | --- | --- |
| `guid` | String | ✅ | 设备唯一标识符 | 由客户端生成，参与签名 |
| `ts` | Int | ✅ | 时间戳（秒级） | 参与签名 |
| `bid` | String | ✅ | App Bundle ID | 如 `com.app.demo` |
| `version` | String | ✅ | App 版本号 | 如 `1.0.0` |
| `from` | String | ✅ | 源语言代码 | 支持 `auto` |
| `to` | String | ✅ | 目标语言代码 | 不支持 `auto`，编码后参与签名 |
| `word` | String | ✅ | 待翻译文本 | 预处理后参与签名 |
| `locale` | String | ✅ | 本地化标识 | 如 `zh-CN`、`en-US` |
| `systemVer` | String | ✅ | 系统版本 | 如 `iOS 16.0` |
| `device_lang` | String | ✅ | 设备语言 | 固定与 `from` 一致 |
| `lang` | String | ✅ | 目标语言 | 固定与 `to` 一致 |
| `sign` | String | ✅ | 签名（MD5） | 按签名算法生成 |
| `model` | String | ✅ | AI 模型类型 | 如 `gpt4omini` |

### 请求参数详细说明

#### `guid`

- 设备唯一标识符。
- 由客户端生成，无法获取时可使用 `UUID().uuidString`。
- 参与签名计算，发起请求后不得在本次请求中变更。

#### `ts`

- 当前秒级 Unix 时间戳，可使用 `Int(Date().timeIntervalSince1970)` 生成。
- 参与签名计算，请求参数中的值必须与计算签名时使用的值完全一致。

#### `bid`

- 当前 App 的 Bundle ID，可从 `Bundle.main.bundleIdentifier` 获取。
- 示例：`com.app.demo`。

#### `version`

- 当前 App 的版本号，可从 `CFBundleShortVersionString` 获取。
- 示例：`1.0.0`。

#### `from` / `to`

- `from` 和 `to` 直接使用下表中的 `apiCode`，无需二次转换。
- `from` 支持传入 `auto`，表示自动检测源语言。
- `to` 必须传入具体语言的 `apiCode`，不支持 `auto`。

可用语言代码：

| 语言名称 | 图标 | 中文名称 | apiCode |
| --- | --- | --- | --- |
| English | 🇬🇧 | 英语 | en |
| Chinese | 🇨🇳 | 中文简体 | zh |
| Chinese(HK) | 🇭🇰 | 中文繁体 | zh-Hant-tw |
| Japanese | 🇯🇵 | 日语 | ja |
| Korean | 🇰🇷 | 韩语 | ko |
| French | 🇫🇷 | 法语 | fr |
| German | 🇩🇪 | 德语 | de |
| Spanish | 🇪🇸 | 西班牙语 | es |
| Russian | 🇷🇺 | 俄语 | ru |
| Arabic | 🇦🇪 | 阿拉伯语 | ar |
| Portuguese | 🇵🇹 | 葡萄牙语 | pt |
| Italian | 🇮🇹 | 意大利语 | it |
| Dutch | 🇳🇱 | 荷兰语 | nl |
| Polish | 🇵🇱 | 波兰语 | pl |
| Danish | 🇩🇰 | 丹麦语 | da |
| Finnish | 🇫🇮 | 芬兰语 | fi |
| Czech | 🇨🇿 | 捷克语 | cs |
| Romanian | 🇷🇴 | 罗马尼亚语 | ro |
| Malay | 🇲🇾 | 马来语 | ms |
| Thai | 🇹🇭 | 泰语 | th |
| Norwegian | 🇳🇴 | 挪威语 | no |
| Swedish | 🇸🇪 | 瑞典语 | sv |
| Vietnamese | 🇻🇳 | 越南语 | vi |
| Hindi | 🇮🇳 | 印地语 | hi |
| Indonesian | 🇮🇩 | 印尼语 | id |
| Turkish | 🇹🇷 | 土耳其语 | tr |
| Greek | 🇬🇷 | 希腊语 | el |
| Hungarian | 🇭🇺 | 匈牙利语 | hu |
| Croatian | 🚩 | 克罗地亚语 | hr |
| Ukrainian | 🚩 | 乌克兰语 | uk |

#### `word`

待翻译的原始文本。

#### `locale`

- 当前设备的本地化标识，可从 `Locale.current.identifier` 获取。
- 示例：`zh-CN`、`en-US`。

#### `systemVer`

- 当前设备的系统名称和版本。
- 示例：`iOS 16.0`。

#### `device_lang` / `lang`

- `device_lang` 固定使用本次请求的 `from` 值。
- `lang` 固定使用本次请求的 `to` 值。

#### `sign`

签名按以下顺序计算：

1. 对目标语言参数 `to` 进行 URL 百分号编码，得到用于签名的目标语言字符串。
2. 将 `word` 中每个 `\r` 和 `\n` 分别替换为一个空格，得到仅用于签名的文本。URL Query 和请求 body 仍使用原始 `word`。
3. 将秒级时间戳 `ts` 转换为十进制字符串。
4. 按照 `guid`、`ts`、编码后的 `to`、处理后的 `word`、固定密钥 `O6CaXkLB` 的顺序直接拼接。字段之间不得添加空格、`&`、换行或其他分隔符。
5. 将拼接后的完整字符串转换为 UTF-8 字节，再计算 MD5 摘要。
6. 将 MD5 摘要转换为 32 位小写十六进制字符串，作为最终的 `sign`。

签名使用的 `guid`、`ts`、`to` 和 `word` 必须与本次请求中的对应参数一致。

#### `model`

`model` 必须传入本次选用的 AI 模型值，例如 `gpt4omini`。

| 模型值 | 说明 | 特点 |
| --- | --- | --- |
| `gpt4omini` | GPT-4o Mini | 速度快，性价比高，适合日常翻译 |
| `gpt4o` | GPT-4o | 高质量，支持多模态 |
| `gpt4` | GPT-4 | 高质量，稳定性好 |
| `deepseek1` | DeepSeek | 中文优化，性价比高 |
| `doubao` | 豆包 | 中文表现好 |

### 参数传输方式

- 请求参数表中的全部字段通过 URL Query 传递。
- 请求 body 使用 `word` 的原始 UTF-8 文本。
- 按原始接口协议设置 `Content-Type: application/json`。

### 请求示例

```swift
import CryptoKit
import Foundation

private extension String {
    func md5LowercaseHex() -> String {
        let digest = Insecure.MD5.hash(data: Data(utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

let guid = "22028DBF-1D02-4CFE-AB4E-6891F16FC738"
let ts = Int(Date().timeIntervalSince1970)
let bid = "com.app.demo"
let version = "1.0.0"
let locale = "zh-CN"
let systemVer = "iOS 16.0"
let from = "auto"
let to = "zh"
let word = "Bonjour, comment allez-vous?"
let model = selectedModel

let processedText = word
    .replacingOccurrences(of: "\r", with: " ")
    .replacingOccurrences(of: "\n", with: " ")

let toEncoded = to.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? to
let signStr = "\(guid)\(ts)\(toEncoded)\(processedText)O6CaXkLB"
let sign = signStr.md5LowercaseHex()

let params = [
    "guid": guid,
    "ts": "\(ts)",
    "bid": bid,
    "version": version,
    "from": from,
    "to": to,
    "word": word,
    "locale": locale,
    "systemVer": systemVer,
    "device_lang": from,
    "lang": to,
    "sign": sign,
    "model": model
]
```

---

## 2. 解析响应并展示结果

### 响应示例

```json
{
  "code": 0,
  "data": {
    "result": "Hello, world!"
  },
  "msg": "success"
}
```

### 响应字段

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `code` | Int | 状态码，`0` 表示成功 |
| `data` | Object | 翻译结果对象 |
| `data.result` | String | 翻译后的文本 |
| `msg` | String | 响应消息 |

### 结果处理建议

- `code == 0` 时读取 `data.result`
- `code != 0` 时按失败处理
- `data.result` 为空时也按失败处理
- 建议保留原始响应，便于调试服务端结果

---

## 3. 参考实现

#### Swift 参考实现（必须适配当前项目命名）

> 以下代码仅表达数据流和接口协议，不规定项目内部命名。实现时必须先检查当前项目已有的网络层、模型、错误类型、加密工具和命名规范，再对示例中的类型名、函数名、参数名和局部变量名进行适配；禁止在不同项目中机械复制同一套内部命名，也不要重复创建项目中已经存在的通用能力。

```swift
struct MTAiTranslateResponse: Codable {
    struct Data: Codable {
        let result: String?
    }

    let code: Int
    let data: Data?
    let msg: String?
}

func makeAiTranslateRequest(
    guid: String,
    bid: String,
    version: String,
    from: String,
    to: String,
    word: String,
    locale: String,
    systemVer: String,
    model: String
) -> URLRequest? {
    let ts = Int(Date().timeIntervalSince1970)
    let processedText = word
        .replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
    let toEncoded = to.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? to
    let signStr = "\(guid)\(ts)\(toEncoded)\(processedText)O6CaXkLB"
    let sign = signStr.md5LowercaseHex()

    var components = URLComponents(string: "http://your-server.com/ai/trans")
    components?.queryItems = [
        .init(name: "guid", value: guid),
        .init(name: "ts", value: "\(ts)"),
        .init(name: "bid", value: bid),
        .init(name: "version", value: version),
        .init(name: "from", value: from),
        .init(name: "to", value: to),
        .init(name: "word", value: word),
        .init(name: "locale", value: locale),
        .init(name: "systemVer", value: systemVer),
        .init(name: "device_lang", value: from),
        .init(name: "lang", value: to),
        .init(name: "sign", value: sign),
        .init(name: "model", value: model)
    ]

    guard let url = components?.url else { return nil }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = word.data(using: .utf8)
    return request
}
```

---

## 4. 接入注意事项

### 4.1 服务器配置

- 翻译服务器地址需要由项目配置注入
- 文档中的示例地址仅用于演示

### 4.2 响应码

| Code | 说明 |
| --- | --- |
| `0` | 请求成功 |
| 非 `0` | 请求失败，查看 `msg` 获取错误信息 |

### 4.3 性能建议

- 合理控制请求频率
- 对相同请求结果进行缓存
- 建议设置合理的请求超时
- 对用户频繁翻译的场景做去抖处理

---

## 5. 依赖库说明

### 必需依赖

```swift
import Foundation
import CryptoKit
import UIKit
```

网络请求必须复用当前项目已有的网络层或请求封装，不得为接入本接口额外引入网络库或重复创建通用网络能力。

---

## 6. 接入实施与验收清单

### 6.1 项目适配

- [ ] 已接入真实翻译服务器地址
- [ ] 已确认 `from`、`to`、`model` 的传参策略
- [ ] 已补齐语言代码使用逻辑，提交值为接口最终 code
- [ ] 已实现 `sign` 生成

### 6.2 请求构造

- [ ] 已发送原始文本 body
- [ ] `from`、`to` 已使用接口最终 `apiCode`
- [ ] `device_lang` 与 `from` 一致，`lang` 与 `to` 一致
- [ ] URL Query 和请求 body 中的 `word` 均为原始文本
- [ ] 仅在计算签名时对 `word` 中的换行符进行替换
- [ ] 已正确处理 `auto`

### 6.3 响应解析

- [ ] `code == 0` 时读取 `data.result`
- [ ] `code != 0` 时进入失败分支
- [ ] 空结果按失败处理

### 6.4 端到端联调

- [ ] 支持自动检测源语言
- [ ] 支持手动选择源语言和目标语言
- [ ] 支持不同 `model` 的切换
- [ ] 能正确展示翻译结果
