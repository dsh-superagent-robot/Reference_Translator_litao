// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

enum RTAppError: Error, LocalizedError, Equatable {
    case rtEmptyTitle
    case rtDuplicateID
    case rtNotFound
    case rtConflict
    case rtCorruptData
    case rtBusy
    case rtNetwork
    case rtTimeout
    case rtServer(String)
    case rtEmptyTranslation
    case rtEmptyInput
    case rtSameLanguage
    case rtUnsupportedLanguage(String)
    case rtConfiguration(String)
    case rtPermissionDenied
    case rtSpeech(String)
    case rtCancelled

    var errorDescription: String? {
        switch self {
        case .rtEmptyTitle: "请填写名称"
        case .rtDuplicateID: "数据标识重复"
        case .rtNotFound: "记录已不存在"
        case .rtConflict: "数据已更新，请刷新后重试"
        case .rtCorruptData: "无法读取保存的数据"
        case .rtBusy: "操作进行中，请稍后重试"
        case .rtNetwork: "网络连接失败，请检查网络后重试"
        case .rtTimeout: "请求超时，请稍后重试"
        case .rtServer(let rtMessage): rtMessage
        case .rtEmptyTranslation: "翻译结果为空，请调整内容后重试"
        case .rtEmptyInput: "请输入需要翻译的内容"
        case .rtSameLanguage: "源语言和目标语言不能相同"
        case .rtUnsupportedLanguage(let rtLanguage): "\(rtLanguage) 暂不支持当前翻译引擎"
        case .rtConfiguration(let rtMessage): rtMessage
        case .rtPermissionDenied: "权限未开启，请在系统设置中允许访问"
        case .rtSpeech(let rtMessage): rtMessage
        case .rtCancelled: "操作已取消"
        }
    }
}
