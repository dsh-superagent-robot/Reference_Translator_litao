# AI语法纠错与润色接口使用文档

## 📖 接口概述

AI语法纠错与 AI 润色功能本质上均使用同一套 AI 问答接口：先通过 `/ai/question` 提交任务并获取问题 ID，再通过 `/ai/answer` 轮询获取最终结果。

两类能力的接口地址、请求参数、解密方式和轮询规则完全一致，差异只在 `msg` 提示词模板：

- **语法纠错**：用于修正语法错误，使句子正确自然，输出单句纠正结果。
- **AI 润色**：用于优化文本表达，使其更自然、准确、流畅，不限定于译文。
- **多场景润色**：用于输出不同场合下的表达版本，如日常、正式、商务、简洁等。

### 接口列表

| 接口名称 | 请求方式 | 说明 |
| --- | --- | --- |
| **[提交 AI 文本处理任务](#1-ai提问)** | POST | 提交待处理文本并获取问题ID |
| **[获取 AI 文本处理结果](#2-获取ai回答)** | POST | 根据问题ID获取最终结果 |

---

## 🔗 API 接口信息

### Host 配置

| 环境 | Host 地址 |
| --- | --- |
| **接口地址** | `${API接口域名}:8110` |

---

## 📋 接口列表

### 1. AI提问

提交待处理文本到 AI 模型，返回问题ID用于后续查询处理结果。

#### 接口信息

| 项目 | 内容 |
| --- | --- |
| **请求方式** | `POST` |
| **接口地址** | `/ai/question` |
| **认证方式** | 无需认证 |

#### 请求参数

**Body 参数 (form-data)**

| 参数名 | 类型 | 必填 | 说明 | 示例 |
| --- | --- | --- | --- | --- |
| `guid` | String | ✅ | 唯一标识符 | 自动在实际App内获取 |
| `bid` | String | ✅ | Bundle ID（应用包标识） | 自动在实际App内获取 |
| `msg` | String | ✅ | AI 文本处理提示词（必须根据功能入口选择下方对应模板） | 语法纠错/AI 润色/多场景润色模板 |
| `model` | String | ✅ | 模型名称 | `"doubao"` |
| `locale` | String | ✅ | 地区语言 | `"zh-Hans"` / `"CN"` |
| `is_stream` | String | ✅ | 固定同步模式 | `"0"`（固定值） |

#### 支持的模型列表（AI 文本处理推荐模型）

| 模型名称 | 模型类型 | 功能说明 |
| --- | --- | --- |
| `deepseek1` | 文本模型 | 解决文本问题，不支持图片 |
| `doubao` | 文本模型 | 解决文本问题，不支持图片 |
| `gpt35` | 文本模型 | 解决文本问题，不支持图片 |
| `gpt4` | 文本模型 | 解决文本问题，不支持图片 |
| `gpt4o` | 文本模型 | 解决文本问题，不支持图片 |
| `gpt4omini` | 文本模型 | 解决文本问题，不支持图片 |

#### 提示词模板（推荐）

必须根据当前功能入口选择对应模板，将用户输入内容拼接到模板中作为 `msg` 提交。禁止在 AI 润色入口继续使用纯语法纠错模板，避免输出被限制为简单纠错。

##### 语法纠错模板

```text
你是一个语法纠错助手。请将用户输入的句子纠正为语法正确、自然流畅的表达。
输出要求：
1) 只输出纠正后的句子；
2) 不要解释，不要添加前后缀；
3) 保持原意，不要扩写内容。
待纠错句子：{{用户输入}}
```

##### AI 润色模板

```text
你是一个文本润色助手。请在保持原意不变的前提下，将用户提供的文本润色为更自然、准确、流畅的表达。
输出要求：
1) 只输出润色后的文本；
2) 不要解释，不要添加标题或前后缀；
3) 不改变原意，不新增事实信息；
4) 保持与输入内容相同的语言。
待润色文本：{{用户输入}}
```

##### 多场景润色模板

```text
你是一个文本润色助手。请在保持原意不变的前提下，为用户提供的文本生成不同使用场景下的表达版本。
输出要求：
1) 输出 3 个版本：日常表达、正式表达、简洁表达；
2) 每个版本使用“场景：文本”的格式单独成行；
3) 不要解释，不要添加额外说明；
4) 不改变原意，不新增事实信息；
5) 保持与输入内容相同的语言。
待润色文本：{{用户输入}}
```

#### 请求示例（注意`API接口域名`需要替换为传入的）

**URL**: `${API接口域名}:8110/ai/question`

**Body (form-data)**:
- guid: `899889`
- bid: `com.example.app`
- msg: 根据功能入口选择上方模板。例如语法纠错入口使用：`你是一个语法纠错助手。请将用户输入的句子纠正为语法正确、自然流畅的表达。输出要求：1) 只输出纠正后的句子；2) 不要解释，不要添加前后缀；3) 保持原意，不要扩写内容。待纠错句子：I has a apple.`
- model: `doubao`
- locale: `CN`
- is_stream: `0`

#### 响应示例

**成功响应 (HTTP 200)**

```json
{
  "code": 0,
  "data": 499,
  "msg": "创建成功"
}
```

**失败响应 (HTTP 404)**

```json
{
  "code": -1,
  "data": null,
  "msg": "资源未找到"
}
```

#### 响应参数说明

| 参数名 | 类型 | 说明 |
| --- | --- | --- |
| `code` | Int | 响应状态码，0表示成功 |
| `data` | Int | 返回的问题ID |
| `msg` | String | 响应消息描述 |

---

### 2. 获取AI回答

根据问题ID查询语法纠错结果。

#### 接口信息

| 项目 | 内容 |
| --- | --- |
| **请求方式** | `POST` |
| **接口地址** | `/ai/answer` |
| **认证方式** | 无需认证 |

#### 请求参数

**Body 参数 (raw JSON)**

| 参数名 | 类型 | 必填 | 说明 | 示例 |
| --- | --- | --- | --- | --- |
| `id` | Int | ✅ | 问题的唯一标识 | `499` |

#### 请求示例

```json
{
  "id": 499
}
```

#### 响应示例

**成功响应 (HTTP 200)**

```json
{
  "code": 0,
  "msg": "查询成功",
  "data": {
    "answer": "I have an apple.",
    "status": 1
  }
}
```

**失败响应 (HTTP 404)**

```json
{
  "code": 404,
  "msg": "未找到对应的问题 ID"
}
```

#### 响应参数说明

| 参数名 | 类型 | 说明 |
| --- | --- | --- |
| `code` | Int | 状态码，0表示成功 |
| `msg` | String | 返回的消息 |
| `data` | Object | 数据对象 |
| `data.answer` | String | AI返回的纠错结果 |
| `data.status` | Int | 状态标识：0-正在获取AI回复 1-获取到完整的AI回复 2-错误 |

---

## 📌 使用流程

1. **提交纠错请求**：通过 `/ai/question` 接口提交待纠错文本，获取问题ID
2. **查询纠错结果**：使用返回的问题ID，调用 `/ai/answer` 接口获取纠错结果
3. **轮询处理**：
   - `is_stream` 固定传 `0`，需要轮询调用回答接口
   - 当 `status=0` 时，持续将获取的内容追加到 answer
   - 当 `status=1` 时，表示获取到完整数据

---

## 💻 Swift 调用示例

### 数据解密扩展

接口返回的数据需要进行 AES-CBC 解密处理：

```swift
import Foundation
import CryptoSwift  // 需要导入 CryptoSwift 库

extension Data {
    var customDecoding: Data? {
        let content = String(data: self, encoding: .utf8)
        if let newContent = content, newContent.count > 16 {
            let prefix: String = String(newContent.prefix(16)) // 截取头16位作为Key和IV
            let ciphertext: String = String(newContent.dropFirst(16)) // 截取后剩余的密文
            let result = Data.decodingDecrypt(encryptText: ciphertext, key: prefix)
            let newData = result?.data(using: .utf8)
            return newData ?? self
        } else {
            return nil
        }
    }
    
    static func decodingDecrypt(encryptText: String, key: String) -> String? {
        guard let data = Data(base64Encoded: encryptText, options: .ignoreUnknownCharacters) else { return nil }
        var decrypted: [UInt8] = []
        do {
            decrypted = try AES(key: key.bytes, blockMode: CBC(iv: key.bytes)).decrypt(data.bytes)
        } catch {
            return nil
        }
        return String(bytes: Data(decrypted).bytes, encoding: .utf8)
    }
}
```

### 1. AI提问接口调用（语法纠错场景，注意`API接口域名`需要替换为传入的）

```swift
import Foundation

// 构造语法纠错提示词：要求只返回纠正后的句子
func buildGrammarCorrectionPrompt(_ input: String) -> String {
    return """
    你是一个语法纠错助手。请将用户输入的句子纠正为语法正确、自然流畅的表达。
    输出要求：
    1) 只输出纠正后的句子；
    2) 不要解释，不要添加前后缀；
    3) 保持原意，不要扩写内容。
    待纠错句子：\(input)
    """
}

// 提交语法纠错请求（包含解密处理）
func submitGrammarCorrection(input: String,
                            model: String = "doubao",
                            completion: @escaping (Result<Int, Error>) -> Void) {
    
    let url = URL(string: "${API接口域名}:8110/ai/question")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    
    // 创建 multipart/form-data
    let boundary = UUID().uuidString
    request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    
    var body = Data()
    
    // 添加文本参数
    let parameters: [String: String] = [
        "guid": "899889",
        "bid": "com.example.app",
        "msg": buildGrammarCorrectionPrompt(input),
        "model": model,
        "locale": "zh-Hans",
        "is_stream": "0"  // 固定同步模式
    ]
    
    for (key, value) in parameters {
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".data(using: .utf8)!)
        body.append("\(value)\r\n".data(using: .utf8)!)
    }
    
    body.append("--\(boundary)--\r\n".data(using: .utf8)!)
    request.httpBody = body
    
    // 发送请求
    URLSession.shared.dataTask(with: request) { data, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        
        guard let encryptedData = data else {
            completion(.failure(NSError(domain: "No Data", code: -1)))
            return
        }
        
        // 解密数据
        guard let decryptedData = encryptedData.customDecoding else {
            completion(.failure(NSError(domain: "Decrypt Error", code: -1)))
            return
        }
        
        // 解析解密后的 JSON
        guard let json = try? JSONSerialization.jsonObject(with: decryptedData) as? [String: Any],
              let code = json["code"] as? Int else {
            completion(.failure(NSError(domain: "Parse Error", code: -1)))
            return
        }
        
        if code == 0, let questionId = json["data"] as? Int {
            completion(.success(questionId))
        } else {
            let msg = json["msg"] as? String ?? "Unknown error"
            completion(.failure(NSError(domain: "API Error", code: code, userInfo: [NSLocalizedDescriptionKey: msg])))
        }
    }.resume()
}

// 使用示例 - 语法纠错
submitGrammarCorrection(input: "I has a apple.", model: "doubao") { result in
    switch result {
    case .success(let questionId):
        print("纠错请求ID: \(questionId)")
    case .failure(let error):
        print("错误: \(error)")
    }
}
```

### 2. 获取AI回答接口调用（获取纠错结果，注意`API接口域名`需要替换为传入的）

```swift
import Foundation

// 获取纠错结果（包含解密处理）
func getAIAnswer(questionId: Int, completion: @escaping (Result<(answer: String, status: Int), Error>) -> Void) {
    
    let url = URL(string: "${API接口域名}:8110/ai/answer")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    
    // 创建请求体
    let requestBody = ["id": questionId]
    request.httpBody = try? JSONSerialization.data(withJSONObject: requestBody)
    
    // 发送请求
    URLSession.shared.dataTask(with: request) { data, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        
        guard let encryptedData = data else {
            completion(.failure(NSError(domain: "No Data", code: -1)))
            return
        }
        
        // 解密数据
        guard let decryptedData = encryptedData.customDecoding else {
            completion(.failure(NSError(domain: "Decrypt Error", code: -1)))
            return
        }
        
        // 解析解密后的 JSON
        guard let json = try? JSONSerialization.jsonObject(with: decryptedData) as? [String: Any],
              let code = json["code"] as? Int else {
            completion(.failure(NSError(domain: "Parse Error", code: -1)))
            return
        }
        
        if code == 0,
           let dataDict = json["data"] as? [String: Any],
           let answer = dataDict["answer"] as? String,
           let status = dataDict["status"] as? Int {
            completion(.success((answer: answer, status: status)))
        } else {
            let msg = json["msg"] as? String ?? "Unknown error"
            completion(.failure(NSError(domain: "API Error", code: code, userInfo: [NSLocalizedDescriptionKey: msg])))
        }
    }.resume()
}

// 使用示例
getAIAnswer(questionId: 499) { result in
    switch result {
    case .success(let response):
        print("纠错结果: \(response.answer)")
        print("状态: \(response.status)") // 0-进行中, 1-完成, 2-错误
    case .failure(let error):
        print("错误: \(error)")
    }
}
```

### 3. 轮询获取完整纠错结果

```swift
import Foundation

// 轮询获取完整的纠错结果
func pollForCompleteAnswer(questionId: Int,
                          interval: TimeInterval = 2.0,
                          maxAttempts: Int = 30,
                          completion: @escaping (Result<String, Error>) -> Void) {
    
    var attempts = 0
    var timer: Timer?
    
    timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
        attempts += 1
        
        getAIAnswer(questionId: questionId) { result in
            switch result {
            case .success(let response):
                // status: 0-进行中, 1-完成, 2-错误
                if response.status == 1 {
                    // 纠错完成
                    timer?.invalidate()
                    completion(.success(response.answer))
                } else if response.status == 2 {
                    // 发生错误
                    timer?.invalidate()
                    completion(.failure(NSError(domain: "AI Error", code: -1, userInfo: [NSLocalizedDescriptionKey: "AI处理错误"])))
                } else if attempts >= maxAttempts {
                    // 超时
                    timer?.invalidate()
                    completion(.failure(NSError(domain: "Timeout", code: -1, userInfo: [NSLocalizedDescriptionKey: "获取纠错结果超时"])))
                }
                // status == 0 继续轮询
                
            case .failure(let error):
                timer?.invalidate()
                completion(.failure(error))
            }
        }
    }
}

// 使用示例
pollForCompleteAnswer(questionId: 499) { result in
    switch result {
    case .success(let answer):
        print("完整纠错结果: \(answer)")
    case .failure(let error):
        print("获取失败: \(error)")
    }
}
```

### 4. 完整调用流程示例（语法纠错）

```swift
// 完整的语法纠错流程
func runGrammarCorrection() {
    // 步骤1: 提交待纠错句子
    submitGrammarCorrection(input: "She go to school yesterday.", model: "doubao") { result in
        switch result {
        case .success(let questionId):
            print("纠错请求已提交，ID: \(questionId)")
            
            // 步骤2: 轮询获取纠错结果
            pollForCompleteAnswer(questionId: questionId) { answerResult in
                switch answerResult {
                case .success(let finalAnswer):
                    print("纠正后句子: \(finalAnswer)")
                case .failure(let error):
                    print("获取纠错结果失败: \(error.localizedDescription)")
                }
            }
            
        case .failure(let error):
            print("提交纠错请求失败: \(error.localizedDescription)")
        }
    }
}
```

---

## ⚠️ 注意事项

1. **提示词约束**：
   - 建议在 `msg` 中使用固定纠错提示词模板
   - 强约束模型“只输出纠正后句子，不做解释”

2. **调用模式**：
   - `is_stream` 固定传 `0`（同步模式）
   - 客户端通过轮询 `/ai/answer` 获取完整纠错结果

3. **请求格式**：
   - 提问接口使用 `form-data` 格式
   - 回答接口使用 `raw JSON` 格式

4. **数据加密**：
   - 所有接口返回的数据都是**加密的**
   - 需要使用 AES-CBC 解密后才能正常解析 JSON
   - 解密流程：
     1. 获取响应的原始 Data
     2. 转换为 UTF-8 字符串
     3. 前16位为 AES Key 和 IV
     4. 后续内容为 Base64 编码的密文
     5. 使用 AES-CBC 解密（Key 和 IV 都是前16位）

5. **错误处理**：
   - 根据返回的 `code` 和 `msg` 进行排查
   - 如果请求中的 `id` 不存在或无效，将返回 404 错误

6. **Swift 开发注意**：
   - 需要导入 CryptoSwift 库进行数据解密
   - 使用 `multipart/form-data` 提交文本时需正确设置 boundary
   - 轮询获取纠错结果时建议设置最大尝试次数避免无限循环
   - 建议对网络请求进行适当的错误处理和重试机制
   - Timer 需要在主线程创建或使用 RunLoop 确保正常运行
