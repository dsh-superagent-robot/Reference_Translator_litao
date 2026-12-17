# AI 问答功能提示词

## 需求说明

1. AI 问答即普通的 AI 对话功能，整体上就是一个聊天界面，用户与 AI 进行对话。
2. 不再支持联网搜索功能，UI 界面不提供联网搜索开关，接口请求不传联网搜索相关参数。
3. UI 功能界面不设置选择模型功能，不提供模型切换入口或选择器。
4. 第三方服务的请求地址（Base URL / 接口地址）、Token（API Key）及实际模型 ID 全部由服务端配置接口下发，客户端不得写死第三方域名、密钥或具体模型版本号。
5. 客户端向服务端配置接口请求时，模型类型 `:type` 只传固定字符串：`deepseek` 或 `doubao`，默认传 `deepseek`。纯文字与图文问答不区分是否有图，统一默认使用 `deepseek`。
6. 支持纯文字及图文问答（图片通过阿里云 OSS 上传获取 URL）。

## 实现功能清单

1. 接入服务端第三方服务配置接口，动态获取 `thirty_party_provider`（接口地址）、`thirty_party_api_key`（Token）与 `thirty_party_default_model`（模型 ID）。
2. 客户端内部仅使用固定模型类型字符串 `deepseek`、`doubao`（默认 `deepseek`），纯文字和图文问答不区分是否有图，统一默认使用 `deepseek`；发送和重试前均获取对应配置。
3. UI 界面不设置选择模型功能，也不设置联网搜索开关。
4. 在首页底部或者应用内工具箱之类的位置添加一个 AI 问答入口，若无特殊说明默认加在首页底部。
5. 若没提供设计稿，则自行设计一个现代化的、美观的聊天界面。
6. 键盘的展开、收起处理，聊天框在键盘收起和展开时的处理。
7. 聊天气泡的图文混合模式处理。
8. 深度思考开关的参数化与展示处理（不涉及联网搜索）。
9. 聊天中 AI 回答的文字气泡必须包含：复制、重试、朗读、分享功能。
10. 聊天气泡中若包含图片内容，点击图片可以查看大图。

## 通用解密流程

第三方服务配置接口返回的加密字符串按以下流程解密。问答接口的 SSE 响应按 Chat Completions 协议直接解析。

1. 服务端返回一段原始响应文本，格式为 `32 字节 ASCII 密钥前缀 + Base64 密文`。
2. 取前 32 字节作为 AES-256 密钥（Key）。
3. 取该密钥的前 16 字节作为 IV。
4. 对剩余字符串进行标准 Base64 解码，得到密文。
5. 使用 AES-256-CBC 解密，并移除 PKCS#7 填充。
6. 将解密后的 UTF-8 文本按 JSON 解析，读取 `code`、`msg` 和 `data`。

## 第三方服务配置获取

客户端通过此接口获取服务端下发的第三方服务地址、Token（API Key）和对应类型的默认模型 ID。

| 项目 | 说明 |
| --- | --- |
| 请求方法 | `POST` |
| 路径 | `http://{IP}:8089/common/security/third-party/config/:type` |
| 请求 Content-Type | `application/json` |

### 请求示例

```bash
curl --request POST 'http://{IP}:8089/common/security/third-party/config/deepseek' \
  --header 'Content-Type: application/json' \
  --data-raw '{
    "guid": "{{guid}}",
    "ts": "{{ts}}",
    "sign": "{{sign}}"
  }'
```

### 参数说明

1. `IP`：填入当前项目对应的服务端 IP（本地调试为 `127.0.0.1`）。
2. `:type`：模型类型，**仅允许传入固定字符串 `deepseek` 或 `doubao`，默认传 `deepseek`**。
   - 纯文字问答与图文问答（含图片）不区分是否有图，统一默认传 `deepseek`。
3. `guid`：string，必填。当前应用的用户合法 UUID（例如 `9786a41f-119d-449f-86ca-6c4f8188d0e0`），一般存储在钥匙串中。
4. `ts`：string，必填。当前 Unix 秒级时间戳，有效期为 10 分钟，且不得晚于服务端当前时间。
5. `sign`：string，必填。请求签名，将 `guid` 与 `ts` 去除首尾空白后按顺序直接拼接，计算 UTF-8 字节的 MD5，输出小写 32 位十六进制字符串，即 `md5(trim(guid) + trim(ts))`。

### 成功响应

接口返回加密字符串，按上方「通用解密流程」解密后得到如下 JSON：

```json
{
  "code": 0,
  "msg": "请求成功",
  "data": {
    "thirty_party_provider": "https://api.weimeta.cn/v1/chat/completions",
    "thirty_party_api_key": "<api_key>",
    "thirty_party_default_model": "deepseek-v4-1-flash-261017"
  }
}
```

| `data` 字段 | 类型 | 说明 |
| --- | --- | --- |
| `thirty_party_provider` | string | 服务端下发的第三方 API 请求地址（Base URL / 完整接口地址），客户端直接使用，不得写死。 |
| `thirty_party_api_key` | string | 服务端下发的第三方 API Key（即 Token），填入问答请求的 `Authorization: Bearer <thirty_party_api_key>`。 |
| `thirty_party_default_model` | string | 服务端按路径 `:type` 下发的单个默认模型 ID（如 `deepseek` 对应 `deepseek-v4-1-flash-261017`，`doubao` 对应 `doubao-seed-2-0-mini-260428`，以服务端实际下发值为准，客户端不得写死）。 |

### 失败响应

业务失败时，解码后 `code` 为 `-1`，`data` 为 `{}`，`msg` 指明原因：

| `msg` | 原因 |
| --- | --- |
| `guid 参数异常` | `guid` 缺失或 UUID 格式错误。 |
| `时间戳参数异常` | `ts` 缺失、无法解析为整数或小于等于 0。 |
| `时间戳已过期` | `ts` 早于服务端当前时间超过 10 分钟，或晚于服务端当前时间。 |
| `签名异常` | `sign` 与服务端计算结果不一致。 |
| `第三方服务配置缺失` | 服务端未配置第三方 API 地址或 API Key。 |
| `第三方默认模型配置异常` | 服务端模型映射为空或解析失败。 |
| `该类型未配置默认模型` | 请求类型没有可用的模型 ID。 |

## AI 问答接口

`deepseek` 与 `doubao` 均通过服务端下发的 `thirty_party_provider` 发起兼容 OpenAI Chat Completions 协议的流式请求，不再支持联网搜索，也不在 UI 提供模型选择功能。

### 路由规则

| 场景 | 配置接口 `:type` | 说明 |
| --- | --- | --- |
| 纯文字问答 / 图文问答（含图片） | `deepseek`（默认） | 不区分是否包含图片，统一默认传 `deepseek`，使用服务端下发的地址、Token 与默认模型 ID；`deepseek` 与 `doubao` 均同时支持纯文字和图文问答。 |

### 纯文字问答请求示例

```bash
curl --location '{{thirty_party_provider}}' \
  --header 'Content-Type: application/json' \
  --header 'Authorization: Bearer {{thirty_party_api_key}}' \
  --data '{
    "model": "{{thirty_party_default_model}}",
    "stream": true,
    "messages": [
      {
        "role": "user",
        "content": "请解释什么是机器学习。"
      }
    ]
  }'
```

### 图文问答请求示例

```bash
curl --location '{{thirty_party_provider}}' \
  --header 'Content-Type: application/json' \
  --header 'Authorization: Bearer {{thirty_party_api_key}}' \
  --data '{
    "model": "{{thirty_party_default_model}}",
    "stream": true,
    "messages": [
      {
        "role": "user",
        "content": [
          {
            "type": "image_url",
            "image_url": {
              "url": "https://example.com/images/view.jpeg"
            }
          },
          {
            "type": "text",
            "text": "图片主要讲了什么?"
          }
        ]
      }
    ]
  }'
```

### 请求说明

1. 请求地址必须直接使用服务端下发的 `thirty_party_provider`，请求头 `Authorization` 使用 `Bearer {{thirty_party_api_key}}`，请求体 `model` 使用服务端下发的 `thirty_party_default_model`。
2. 多轮对话历史由客户端维护，按时间顺序放入 `messages` 数组回传。
3. 图文问答中的图片 URL 需要阅读 `$HOME/Documents/GitHub/AITemplate/Prompt/factory/通用/API文档/媒体/阿里OSS-CocoaPods接入指南.md`，通过阿里云 OSS 上传获取。
4. 不传 `web_search`、`tools`、`web_search_options` 等任何联网搜索参数。
5. 接口通过 SSE 流式返回，需要在 UI 上实时展示思考过程与回答正文；流式刷新应做节流与性能优化，避免高频重绘导致卡顿。

### 图片数量与大小限制

同一条用户消息可携带多张图片，在 `messages[].content` 中为每张图放一个 `image_url` 内容块，文字放在同一个内容数组中。单次请求可容纳的图片数量取决于模型上下文窗口、各张图片占用的 token 以及本次问题和历史消息的长度。[火山方舟《图片理解》](https://docs.volcengine.com/docs/ark/image-understanding?lang=zh)

使用 OSS 签名 URL 传入图片时，按单张图片小于 **10 MB** 准备。上限针对模型服务通过 URL 下载到的最终图片文件。原图大小、JSON 请求体大小和范围读取返回的分段长度都不能代替最终文件大小。图片还应符合像素要求：宽、高均大于 14 像素，总像素不超过 3600 万，宽高比在 1:150 至 150:1 之间。[火山方舟《图片理解》](https://docs.volcengine.com/docs/ark/image-understanding?lang=zh)

各项目应结合官方单图限制、业务清晰度需求、网络环境和内存预算设置压缩策略，并统一用于新消息、历史附图及重试。可采用 JPEG 最长边 2048 像素、编码后单张不超过 8 MiB 的保守配置，超出预算时继续降低分辨率或质量并检查最终字节数。客户端原图接收上限和单次选择数量由各项目自行确定，压缩应在后台执行，并展示准备及上传状态。iOS 可使用 Image I/O 按实际像素降采样，避免设备屏幕倍率放大输出尺寸。

图文请求曾收到 HTTP 400 `InvalidParameter.OversizeImage`，服务端报告最终图片为 **16.21 MiB**，超过该次请求上限 **9.95 MiB**。排查此类错误时，各项目应记录压缩前后的字节数、最终上传图片的像素尺寸、处理阶段、HTTP 状态码、错误码和请求 ID，并用同一请求标识关联准备、上传和模型请求日志。

### SSE 响应格式示例

接口返回 `Content-Type: text/event-stream`，采用兼容 Chat Completions 的 SSE 格式，每个数据块由 `data:` 行组成，块之间以空行分隔，流结束时返回 `data: [DONE]`：

```text
data: {"choices":[{"delta":{"reasoning_content":"用户","role":"assistant"},"index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: {"choices":[{"delta":{"reasoning_content":"需要","role":"assistant"},"index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: {"choices":[{"delta":{"reasoning_content":"\n","encrypted_content":"一段较长的加密字符串","role":"assistant"},"index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: {"choices":[{"delta":{"content":"这幅","role":"assistant"},"index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: {"choices":[{"delta":{"content":"图","role":"assistant"},"index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: {"choices":[{"delta":{"content":"","role":"assistant"},"finish_reason":"stop","index":0}],"created":1787211973,"id":"021787211970850b566464da517b102b4cb09cdfd60e7ee27b6de","model":"deepseek-v4-1-flash-261017","service_tier":"default","object":"chat.completion.chunk","usage":null}

data: [DONE]
```

实际响应中的 `reasoning_content` 和 `content` 会拆成大量很短的增量片段，可能是一个字、一个词、标点或换行，不能假设每次回调都是完整句子。

### Chat Completions SSE 数据结构

每个 JSON 数据块的主要结构如下：

```json
{
  "id": "本次请求的响应 ID",
  "object": "chat.completion.chunk",
  "created": 1787211973,
  "model": "服务端下发的模型 ID",
  "service_tier": "default",
  "choices": [
    {
      "index": 0,
      "delta": {
        "role": "assistant",
        "reasoning_content": "思考过程增量，或 content 表示最终回答增量"
      },
      "finish_reason": "仅结束数据块中出现"
    }
  ],
  "usage": null
}
```

同一次请求中，各数据块的 `id` 保持一致。正常单回答场景读取 `choices[0]`；更通用的实现应按 `choices[*].index` 分别维护缓冲区。

### Chat Completions SSE 解析规则

1. 按标准 SSE 协议按 UTF-8 字节读取数据，以空行作为一个数据块的结束，兼容 LF、CRLF、注释行、心跳以及多行 `data:`。
2. 取出 `data:` 后的内容：
   - 如果内容是 `[DONE]`，表示 SSE 流传输结束，不要将其当作 JSON 解析。
   - 否则将内容反序列化为 JSON，并读取 `choices`。
3. 思考过程：
   - 当 `choices[0].delta.reasoning_content` 存在时，按到达顺序追加到「思考过程」缓冲区；若用户开启了深度思考开关，实时显示思考过程。
   - `reasoning_content` 可能为空字符串，也可能只包含换行，解析时允许空值，不应因此判定请求失败。
   - `delta` 可能包含 `encrypted_content`，该字段不是展示文本，聊天界面只需忽略或原样保留，不要追加到思考过程或最终回答。
4. 最终回答：
   - 当 `choices[0].delta.content` 存在时，将其按到达顺序追加到最终回答缓冲区并实时显示。
   - 应根据字段名（`reasoning_content` vs `content`）分流，不要仅依赖先后顺序。
   - `delta.role` 会在增量中重复返回 `assistant`，无需追加到文本。
5. 完成状态：
   - 收到包含 `choices[0].finish_reason` 的 JSON 数据块，表示模型内容生成结束（正常完成时为 `stop`）。
   - 随后会收到 `data: [DONE]`，表示 SSE 连接层面的正常结束。建议同时记录 `finish_reason`，并以 `[DONE]` 作为停止读取流的最终标志。
6. Token 用量：
   - 流式数据块中的 `usage` 可能为 `null`，不能强制依赖流式响应中的 `usage` 判定成功。
7. 异常处理：
   - HTTP 非 2xx 或返回普通 JSON 错误时，不要按 SSE 解析。
   - 连接提前关闭且未收到 `[DONE]`，或者没有得到任何有效 `content`，应按 SSE / 响应失败处理，并允许用户重试。
   - 若 `finish_reason` 不是 `stop`，应保留其原值用于判断截断、内容过滤或其他结束原因，不应统一视为成功。

### 推荐的数据处理流程

```text
收到 SSE 数据块
  ├─ data == [DONE]
  │    └─ 结束读取，并检查是否已经得到有效最终回答
  └─ data 为 JSON
       └─ 遍历 choices
            ├─ delta.reasoning_content -> 累加并按深度思考状态显示思考过程
            ├─ delta.content           -> 累加并实时显示最终回答
            ├─ delta.encrypted_content -> 不展示，忽略或原样保存
            └─ finish_reason           -> 记录模型结束原因
```

## 打点

AI 问答功能需要在代码中接入如下打点逻辑。

优先复用项目已有的统一上报函数，并将事件 ID、参数和 AI 问答业务逻辑保留在宿主 App：

若统一上报函数位于订阅 SDK 且无法从外部调用，只允许将其访问级别调整为 `public`，不得修改函数实现或在 SDK 中新增 AI 问答专用代码。

| 事件 ID | 事件名称 | 事件描述 |
| --- | --- | --- |
| `60301` | `ai_chat_entry_click` | 用户每次点击 AI 问答入口时上报一次。 |
| `60302` | `ai_chat_page_view` | AI 问答页面每次完成展示时上报一次。 |
| `60304` | `ai_chat_deep_thinking_toggle` | 用户切换深度思考开关时上报，并携带 `enabled`。 |
| `60305` | `ai_chat_image_select` | 用户成功选择或拍摄图片并将其加入待发送内容时上报一次。 |
| `60306` | `ai_chat_send_click` | 用户点击发送且输入内容通过本地校验时上报，并携带 `model`、`contentType` 与 `deepThinkingEnabled`。 |
| `60307` | `ai_chat_response_success` | 一次问答请求通过 SSE 完整返回有效回答时上报，并携带 `model` 与请求耗时 `duration`。 |
| `60308` | `ai_chat_response_failure` | 第三方配置获取、图片上传、网络请求、SSE 解析或内容解密任一环节失败时上报；同一次请求只上报一次，并携带 `model`、`stage` 与 `errReason`。 |
| `60309` | `ai_chat_copy_click` | 用户点击 AI 回答气泡的复制按钮时上报一次。 |
| `60310` | `ai_chat_retry_click` | 用户点击 AI 回答气泡的重试按钮时上报一次。 |
| `60311` | `ai_chat_read_aloud_click` | 用户点击 AI 回答气泡的朗读按钮时上报一次。 |
| `60312` | `ai_chat_share_click` | 用户点击 AI 回答气泡的分享按钮时上报一次。 |
| `60313` | `ai_chat_image_preview` | 用户点击聊天气泡中的图片并成功打开大图预览时上报一次。 |

实现时应逐项核对上报函数的形参与实参，确保事件 ID、事件名称及业务参数均传入语义对应的形参；事件描述只用于确定触发时机。

`60306.contentType` 使用 `text` 或 `image_text`；`model` 使用本次请求实际传入配置接口的固定字符串 `deepseek` 或 `doubao`（默认 `deepseek`）。`60307` 与 `60308` 对同一次问答请求互斥；`60308.stage` 根据实际失败阶段使用 `validation`、`token`（第三方服务配置获取阶段）、`upload`、`network`、`sse`、`decrypt` 或 `response`。

## 客户端实现注意事项（2026-12-16 联调补充）

以下问题均在按本文件接入后的真实联调中复现。接口协议不变，但客户端必须按本节处理，否则会出现“配置接口、HTTP 状态码和网络都正常，AI 回答仍全部失败或为空”的情况。

### 1. SSE 数据块边界不能依赖会丢弃空行的按行 API（Swift）

Swift 的 `URLSession.AsyncBytes.lines`（`AsyncLineSequence`）迭代时会跳过空行。若按本文件“以空行作为一个数据块的结束”实现为：

```swift
for try await line in bytes.lines {
    if line.isEmpty {
        // 处理已累积的 data 行
    } else if line.hasPrefix("data:") {
        // 累积
    }
}
```

`line.isEmpty` 永远不会成立，所有 `data:` 行会被拼成一段，最终 `JSONSerialization` 报：

```text
NSCocoaErrorDomain 3840
Garbage at end around line 2, column 0
```

实测一次回答在流结束时已累积 301/342/326 条 `data:` 行才统一解析，导致所有依赖该 SSE 解析的 AI 功能失败。

修正要求：

- 不要用 `.lines` 的返回值判断空行。需要兼容空行和多行 `data:` 时，按 UTF-8 字节自行分行并保留空行；
- 本接口当前实际响应为“一条 `data:` 行就是一个完整 JSON 事件”，也可以逐条解析每个 `data:` 行，收到 `[DONE]` 后结束；
- 两种方式都必须验证多数据块、`[DONE]`、空行、注释/心跳行、LF 与 CRLF；
- 禁止把整段流的所有 `data:` 行用 `\n` 拼接后只解析一次。

保留空行的伪代码：

```text
buffer = []
dataLines = []
for byte in bytes:
    if byte != LF:
        buffer.append(byte)
        continue
    line = stripTrailingCR(buffer)
    buffer = []
    if line.isEmpty:
        if dataLines not empty:
            handle(dataLines.joined("\n"))
            dataLines = []
    else if line starts with "data:":
        dataLines.append(trim(line after "data:"))
```

### 2. `reasoning_content` 也计入 `max_tokens`，预算不足时正文为空

本接口的模型可能返回 `reasoning_content`。实测该字段与 `content` 共用 `max_tokens` 预算：思考过程先消耗预算，耗尽后 `finish_reason` 为 `length`，`content` 为空。此时即使已收到 `[DONE]`，也没有有效回答。

实测数据（model=`deepseek-v4-1-flash-261017`，模型 ID 以配置接口实际下发为准）：

| 场景 | max_tokens | reasoning 字符 | content 字符 | finish_reason |
| --- | --- | --- | --- | --- |
| 语境解析 | 900 | 1682 | 0 | length |
| 语境解析 | 2048 | 4213 | 220 | stop |
| 音译 | 200 | — | 0 | length |
| 音译 | 2048 | 3235 | 196 | stop |

修正要求：

- 不要把 200~900 这类小预算用于可能触发思考的请求。
- 建议最低预算：语境解析 4096；含义、音译、替代译文、建议词 2048；写作 4096；AI 对话 8192。实际以模型上限为准；预算只是上限，不会强制生成。
- 只有 `content` 非空才算有效回答。仅收到 `[DONE]`、`finish_reason=stop` 或只有 `reasoning_content` 都不算成功。
- 当 `finish_reason=length` 且 `content` 为空时，可把 `max_tokens` 翻倍重试一次（建议上限 8192）；仍为空再向用户报错。
- 不要把 `reasoning_content` 当作最终回答展示或落库。

### 3. 诊断与验收要求

- 记录 `max_tokens`、`finish_reason`、`reasoning` 字符数、`content` 字符数和最终错误类型；不要记录用户原文、完整回答或 API Key。
- 错误分类要区分 SSE 解析失败、HTTP 非 2xx、空内容、配置获取失败。
- 验收必须覆盖长文本、思考型模型和至少一次包含 `reasoning_content` 的真实响应；确认每个语境分类都产出了正文，而不是只确认 `[DONE]` 到达。
