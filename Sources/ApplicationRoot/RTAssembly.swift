// Architecture: ModelViewUpdate
// Layer: Application
import Foundation
import SwiftUI
import StoreKit
import UIKit
import NaturalLanguage

enum RTRoute: Hashable {
    case rtTranslate
    case rtCamera
    case rtAR
    case rtChat
    case rtConversation
    case rtHistory
    case rtFavorites
    case rtSettings
    case rtLanguages
    case rtModels
    case rtTheme
    case rtOfflinePacks
    case rtAbout
    case rtPrivacy
    case rtReading(UUID)
}

enum RTFullScreen: Identifiable {
    case rtOnboarding
    case rtPaywall

    var id: String {
        switch self {
        case .rtOnboarding: "onboarding"
        case .rtPaywall: "paywall"
        }
    }
}

struct RTTranslationOutcome: Sendable {
    let rtText: String
    let rtDetectedSource: String?
    let rtUsedOffline: Bool
}

@MainActor
final class RTAppEnvironment: ObservableObject {
    @Published var rtSnapshot: RTSnapshot = RTSnapshot()
    @Published var rtPath: [RTRoute] = []
    @Published var rtFullScreen: RTFullScreen?
    @Published var rtToast: String?
    @Published var rtIsBootstrapped = false
    @Published var rtIsWorking = false
    @Published var rtShowOnboardingAfterBootstrap = false

    let rtPreferences: RTPreferencesStore
    let rtFeature: RTFeature
    let rtStore: RTStoreManager
    let rtOffline: RTOfflineTranslationService
    let rtAI: RTAIClient
    let rtTranslator: RTHuoshanClient
    let rtBaidu: RTBaiduClient
    let rtTTS: RTTTSService

    private var rtPendingUnlockAction: (@MainActor () -> Void)?
    private var rtBootstrappedOnce = false

    init(
        rtFeature: RTFeature,
        rtPreferences: RTPreferencesStore = .rtShared,
        rtStore: RTStoreManager = RTStoreManager(),
        rtOffline: RTOfflineTranslationService = .rtShared,
        rtAI: RTAIClient = RTAIClient(),
        rtTranslator: RTHuoshanClient = RTHuoshanClient(),
        rtBaidu: RTBaiduClient = RTBaiduClient(),
        rtTTS: RTTTSService = .rtShared
    ) {
        self.rtFeature = rtFeature
        self.rtPreferences = rtPreferences
        self.rtStore = rtStore
        self.rtOffline = rtOffline
        self.rtAI = rtAI
        self.rtTranslator = rtTranslator
        self.rtBaidu = rtBaidu
        self.rtTTS = rtTTS
    }

    var rtIsPremium: Bool { rtStore.rtIsPremium }

    func rtBootstrap() async {
        guard !rtBootstrappedOnce else { return }
        rtBootstrappedOnce = true
        do {
            rtSnapshot = try await rtFeature.rtLoad()
            let rtIsUITest = ProcessInfo.processInfo.environment["RT_UI_TEST"] == "1"
            if ProcessInfo.processInfo.environment["RT_UI_TEST_RESET"] == "1" {
                rtPreferences.rtResetForUITests()
                if !rtSnapshot.rtRecords.isEmpty {
                    rtSnapshot = try await rtFeature.rtSend(.rtRemoveAll)
                }
            }
            rtIsBootstrapped = true
            if rtIsUITest || ProcessInfo.processInfo.arguments.contains("-RTSkipOnboarding") {
                rtPreferences.rtCompleteOnboarding()
            } else if !rtPreferences.rtPreferences.rtHasCompletedOnboarding {
                rtFullScreen = .rtOnboarding
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-RTVerifySeed"), rtSnapshot.rtRecords.isEmpty {
                let rtSeedA = RTRecord(
                    rtSourceText: "Hello, how are you?",
                    rtTargetText: "你好，你好吗？",
                    rtSourceLanguage: "en",
                    rtTargetLanguage: "zh",
                    rtOrigin: .rtText
                )
                let rtSeedB = RTRecord(
                    rtSourceText: "Where is the nearest station?",
                    rtTargetText: "最近的车站在哪里？",
                    rtSourceLanguage: "en",
                    rtTargetLanguage: "zh",
                    rtTransliteration: "nǐ hǎo",
                    rtOrigin: .rtCamera
                )
                rtSnapshot = try await rtFeature.rtChange(.rtSave(rtSeedA))
                rtSnapshot = try await rtFeature.rtChange(.rtSave(rtSeedB))
            }
            rtApplyVerificationRoute()
            #endif
        } catch {
            rtToast = "本地数据读取失败：\(error.localizedDescription)"
            rtIsBootstrapped = true
        }
    }

    func rtReload() async {
        do {
            rtSnapshot = try await rtFeature.rtLoad()
        } catch {
            rtToast = error.localizedDescription
        }
    }

    func rtSaveRecord(_ rtRecord: RTRecord) {
        Task {
            do {
                rtSnapshot = try await rtFeature.rtChange(.rtSave(rtRecord))
            } catch {
                rtToast = "历史记录保存失败：\(error.localizedDescription)"
            }
        }
    }

    func rtToggleFavorite(_ rtRecord: RTRecord) {
        Task {
            do {
                rtSnapshot = try await rtFeature.rtChange(.rtToggleFavorite(rtRecord.id))
            } catch {
                rtToast = "收藏状态更新失败：\(error.localizedDescription)"
            }
        }
    }

    func rtDeleteRecord(_ rtRecord: RTRecord) {
        Task {
            do {
                rtSnapshot = try await rtFeature.rtChange(.rtDelete(rtRecord.id))
            } catch {
                rtToast = "删除失败：\(error.localizedDescription)"
            }
        }
    }

    func rtClearHistory() {
        Task {
            do {
                rtSnapshot = try await rtFeature.rtSend(.rtRemoveAll)
            } catch {
                rtToast = "清空失败：\(error.localizedDescription)"
            }
        }
    }

    func rtTranslate(rtText: String, rtSource: String, rtTarget: String) async throws -> RTTranslationOutcome {
        let rtInput = rtText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtInput.isEmpty else { throw RTAppError.rtEmptyInput }
        guard rtSource != rtTarget else { throw RTAppError.rtSameLanguage }
        if rtPreferences.rtPreferences.rtOnDeviceTranslation {
            if rtSource == RTLanguageCatalog.rtAutoCode {
                throw RTAppError.rtConfiguration("离线翻译需要手动选择源语言")
            }
            let rtResult = try await rtOffline.rtTranslate(rtText: rtInput, rtSource: rtSource, rtTarget: rtTarget)
            return RTTranslationOutcome(rtText: rtResult, rtDetectedSource: rtSource, rtUsedOffline: true)
        }
        let rtModel = rtPreferences.rtPreferences.rtTranslationModel
        switch rtModel {
        case .rtVolcano:
            let rtResult = try await rtTranslator.rtTranslate(rtText: rtInput, rtSource: rtSource, rtTarget: rtTarget)
            return RTTranslationOutcome(rtText: rtResult.rtText, rtDetectedSource: rtResult.rtDetectedSource, rtUsedOffline: false)
        case .rtDeepSeek, .rtDoubao:
            guard let rtModelValue = rtModel.rtAIModelValue else {
                throw RTAppError.rtConfiguration("翻译模型未配置")
            }
            let rtResult = try await rtAI.rtAITranslate(
                rtText: rtInput,
                rtSource: rtSource,
                rtTarget: rtTarget,
                rtModel: rtModelValue
            )
            return RTTranslationOutcome(rtText: rtResult.rtText, rtDetectedSource: rtSource == "auto" ? nil : rtSource, rtUsedOffline: false)
        }
    }

    func rtDetectLanguage(rtText: String) -> String? {
        let rtRecognizer = NLLanguageRecognizer()
        rtRecognizer.processString(rtText)
        guard let rtDominant = rtRecognizer.dominantLanguage?.rawValue else { return nil }
        let rtHypotheses = rtRecognizer.languageHypotheses(withMaximum: 2)
            .sorted { $0.value > $1.value }
        guard let rtTop = rtHypotheses.first, rtTop.value >= 0.5 else { return nil }
        if rtHypotheses.count > 1, rtTop.value - rtHypotheses[1].value < 0.2 { return nil }
        let rtBase = String(rtDominant.split(separator: "-").first ?? Substring(rtDominant))
        if rtBase == "zh" {
            return rtDominant.lowercased().contains("hant") ? "zh-Hant" : "zh"
        }
        return RTLanguageCatalog.rtLanguage(rtCode: rtBase) != nil ? rtBase : nil
    }

    func rtRequestPremium(rtAction: @escaping @MainActor () -> Void) {
        if rtStore.rtIsPremium {
            rtAction()
            return
        }
        rtPendingUnlockAction = rtAction
        rtPresentPaywall()
    }

    func rtPresentPaywall() {
        rtStore.rtPurchaseSucceeded = false
        rtFullScreen = .rtPaywall
    }

    func rtUnlockSucceeded() {
        let rtAction = rtPendingUnlockAction
        rtPendingUnlockAction = nil
        rtFullScreen = nil
        guard let rtAction else { return }
        Task { @MainActor in
            for _ in 0..<10 {
                await rtStore.rtRefreshEntitlement()
                if rtStore.rtIsPremium { break }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            guard rtStore.rtIsPremium else { return }
            try? await Task.sleep(nanoseconds: 350_000_000)
            rtAction()
        }
    }

    func rtClosePaywall() {
        rtPendingUnlockAction = nil
        rtFullScreen = nil
    }

    func rtCompleteOnboarding() {
        rtPreferences.rtCompleteOnboarding()
        rtFullScreen = nil
    }

    func rtShowToast(_ rtMessage: String) {
        rtToast = rtMessage
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if rtToast == rtMessage { rtToast = nil }
        }
    }

    #if DEBUG
    private func rtApplyVerificationRoute() {
        let rtArguments = ProcessInfo.processInfo.arguments
        guard let rtIndex = rtArguments.firstIndex(of: "-RTVerifyRoute"), rtArguments.count > rtIndex + 1 else { return }
        let rtRoute = rtArguments[rtIndex + 1].lowercased()
        switch rtRoute {
        case "translate": rtPath = [.rtTranslate]
        case "camera": rtPath = [.rtCamera]
        case "ar": rtPath = [.rtAR]
        case "chat": rtPath = [.rtChat]
        case "conversation": rtPath = [.rtConversation]
        case "history": rtPath = [.rtHistory]
        case "favorites": rtPath = [.rtFavorites]
        case "settings": rtPath = [.rtSettings]
        case "languages": rtPath = [.rtLanguages]
        case "models": rtPath = [.rtModels]
        case "theme": rtPath = [.rtTheme]
        case "offline": rtPath = [.rtOfflinePacks]
        case "about": rtPath = [.rtAbout]
        case "privacy": rtPath = [.rtPrivacy]
        case "paywall": rtPresentPaywall()
        case "onboarding": rtFullScreen = .rtOnboarding
        case "reading":
            if let rtFirst = rtSnapshot.rtRecords.first { rtPath = [.rtReading(rtFirst.id)] }
        default: break
        }
    }
    #endif

    func rtHandleDeepLink(_ rtURL: URL) {
        guard rtURL.scheme?.lowercased() == "translatelitao" else { return }
        let rtRoute = (rtURL.host ?? rtURL.path.replacingOccurrences(of: "/", with: "")).lowercased()
        switch rtRoute {
        case "translate":
            rtPath = [.rtTranslate]
        case "camera":
            rtPath = [.rtCamera]
        case "ar":
            rtPath = [.rtAR]
        case "speech":
            rtPath = [.rtTranslate]
        case "conversation":
            rtPath = [.rtConversation]
        case "favorites":
            rtPath = [.rtFavorites]
        case "translation", "home":
            rtPath = []
        case "openrateapp":
            rtPath = [.rtSettings]
            Task {
                try? await Task.sleep(nanoseconds: 600_000_000)
                if let rtScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                    await AppStore.requestReview(in: rtScene)
                }
            }
        case "keyboardpaywall":
            rtPresentPaywall()
        default:
            rtToast = "该链接暂不支持"
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Application
@MainActor
enum RTAssembly {
    static func rtMake(rtURL: URL) -> RTAppEnvironment {
        let rtRepository = RTFileStorage(rtURL: rtURL)
        let rtFeature = RTFeature(rtRepository: rtRepository)
        return RTAppEnvironment(rtFeature: rtFeature)
    }

    static func rtSupportURL() throws -> URL {
        let rtSupport = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        )
        let rtIdentity = Bundle.main.bundleIdentifier ?? "ReferenceTranslation"
        let rtFolder = rtSupport.appendingPathComponent(rtIdentity, isDirectory: true)
        try FileManager.default.createDirectory(at: rtFolder, withIntermediateDirectories: true)
        return rtFolder.appendingPathComponent("plan-o-records.json")
    }
}

