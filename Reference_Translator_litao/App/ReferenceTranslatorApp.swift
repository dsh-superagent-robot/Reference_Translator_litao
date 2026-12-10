import SwiftUI
import StoreKit

@main
struct ReferenceTranslatorApp: App {
    @StateObject private var themeManager = ThemeManager()
    @StateObject private var settings = SettingsStore()
    @StateObject private var appState = AppState()
    @StateObject private var history = HistoryStore()
    @StateObject private var news = NewsStore()
    @StateObject private var store = StoreKitService()
    @StateObject private var quota = QuotaManager()
    @StateObject private var network = NetworkMonitor()
    @StateObject private var speech = SpeechRecognizer()
    @StateObject private var speechSynthesizer = SpeechSynthesizer.shared
    @StateObject private var appIcon = AppIconManager()

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themeManager)
                .environmentObject(settings)
                .environmentObject(appState)
                .environmentObject(history)
                .environmentObject(news)
                .environmentObject(store)
                .environmentObject(quota)
                .environmentObject(network)
                .environmentObject(speech)
                .environmentObject(speechSynthesizer)
                .environmentObject(appIcon)
                .preferredColorScheme(.light)
                .onOpenURL { url in
                    appState.handle(url: url, settings: settings)
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        Task { await store.refreshEntitlement() }
                    } else {
                        speech.stop()
                        speechSynthesizer.stop()
                    }
                }
        }
    }
}

// MARK: - 根视图

struct RootView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var appIcon: AppIconManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if settings.hasCompletedOnboarding {
                AppShell()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .onAppear {
            theme.isDark = colorScheme == .dark
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let index = args.firstIndex(of: "-uiTestApplyIcon"), index + 1 < args.count,
               let option = AppIconOption.all.first(where: { $0.id == args[index + 1] }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { appIcon.apply(option) }
            }
            #endif
        }
        .onChange(of: colorScheme) { newValue in
            theme.isDark = newValue == .dark
        }
        .fullScreenCover(item: $appState.paywall) { context in
            PaywallView(context: context)
        }
        .animation(.easeInOut(duration: 0.28), value: settings.hasCompletedOnboarding)
    }
}
