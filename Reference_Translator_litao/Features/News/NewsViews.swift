import SwiftUI
import UIKit

// MARK: - 新闻流

struct NewsFeedView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var news: NewsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var network: NetworkMonitor

    @State private var showChannels = false
    @State private var showSearch = false
    @State private var searchText = ""
    @State private var enteredAt = Date()

    private var displayed: [NewsArticle] {
        news.feed(query: searchText)
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                if showSearch {
                    AirSearchBar(text: $searchText, placeholder: "搜索新闻")
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
                content
            }
        }
        .sheet(isPresented: $showChannels) {
            NewsChannelView()
                .onDisappear {
                    Task { await news.loadFeed(forceError: !network.isConnected) }
                }
        }
        .airToast($newsToast)
        .onAppear {
            enteredAt = Date()
            AnalyticsService.shared.log("Home_Tap_News")
            AnalyticsService.shared.log("News_Start")
            Task { await news.loadFeed(forceError: !network.isConnected) }
        }
        .onDisappear {
            AnalyticsService.shared.log("News_End")
            AnalyticsService.shared.log("News_Time", ["seconds": Int(Date().timeIntervalSince(enteredAt))])
        }
    }

    @State private var newsToast: String?

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            VStack(alignment: .leading, spacing: 1) {
                Text("新闻阅读")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text(news.selectedSourceIDs.isEmpty ? "选择频道后开始阅读" : "\(news.selectedSourceIDs.count) 个频道 · 原文与译文对照")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button {
                withAnimation { showSearch.toggle() }
                if !showSearch { searchText = "" }
            } label: {
                Image(systemName: showSearch ? "xmark" : "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showSearch ? "关闭搜索" : "搜索")
            Button {
                AnalyticsService.shared.log("News_Tap_Channels")
                showChannels = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("频道设置")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        if news.isLoading && news.articles.isEmpty {
            VStack(spacing: 10) {
                ProgressView().tint(theme.brand)
                Text("正在加载新闻…").font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = news.errorMessage {
            VStack {
                Spacer()
                AirEmptyState(icon: "wifi.exclamationmark",
                              title: "加载失败",
                              message: error,
                              actionTitle: "重试") {
                    Task { await news.loadFeed(forceError: !network.isConnected) }
                }
                Spacer()
            }
        } else if news.selectedSourceIDs.isEmpty {
            VStack {
                Spacer()
                AirEmptyState(icon: "newspaper",
                              title: "还没有选择频道",
                              message: "选择感兴趣的频道，新闻会按频道与语言为你呈现。",
                              actionTitle: "选择频道") {
                    showChannels = true
                }
                Spacer()
            }
        } else if displayed.isEmpty {
            VStack {
                Spacer()
                AirEmptyState(icon: searchText.isBlank ? "tray" : "magnifyingglass",
                              title: searchText.isBlank ? "这里还没有内容" : "没有找到相关内容",
                              message: searchText.isBlank ? "稍后下拉刷新，或换几个频道看看。" : "换一个关键词试试。",
                              actionTitle: searchText.isBlank ? "管理频道" : nil) {
                    showChannels = true
                }
                Spacer()
            }
        } else {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    if !searchText.isBlank {
                        HStack {
                            Text("搜索结果 · \(displayed.count) 条")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(theme.contentSecondary)
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                    }
                    ForEach(displayed) { article in
                        Button {
                            AnalyticsService.shared.log("News_Tap_Article", ["id": article.id])
                            appState.open(.newsArticle(article.id))
                        } label: {
                            articleCell(article)
                        }
                        .buttonStyle(.plain)
                    }
                    Color.clear.frame(height: 24)
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
            }
            .refreshable {
                await news.loadFeed(forceError: !network.isConnected)
            }
        }
    }

    private func articleCell(_ article: NewsArticle) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(article.gradient)
                Image(systemName: article.imageSymbol)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(width: 86, height: 86)

            VStack(alignment: .leading, spacing: 6) {
                Text(article.displayTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 5) {
                    Text(article.source)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(theme.contentSecondary)
                    Text("·")
                        .foregroundStyle(theme.contentTertiary)
                    Text(DateFormatters.relative(article.publishedAt))
                        .font(.system(size: 9))
                        .foregroundStyle(theme.contentTertiary)
                    Spacer()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.separator.opacity(0.18)))
    }
}

// MARK: - 频道页

struct NewsChannelView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var news: NewsStore

    @State private var scope = 0
    @State private var searchText = ""

    private var filtered: [NewsChannel] {
        var result = news.channels
        if scope == 1 { result = result.filter { news.selectedSourceIDs.contains($0.id) } }
        let query = searchText.trimmed
        if !query.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query) }
        }
        return result
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                AirSegmentedControl(items: ["全部频道", "已选"], selection: $scope)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                AirSearchBar(text: $searchText, placeholder: "搜索频道")
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                if filtered.isEmpty {
                    AirEmptyState(icon: "tray", title: scope == 1 ? "还没有已选频道" : "没有找到频道")
                } else {
                    List {
                        ForEach(filtered) { channel in
                            Button {
                                news.toggleSource(channel.id)
                                Haptics.selection()
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(channel.isGoogleNews ? theme.color(.airActionRed).opacity(0.12) : theme.brand.opacity(0.10))
                                            .frame(width: 34, height: 34)
                                        Image(systemName: channel.isGoogleNews ? "globe" : "newspaper.fill")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(channel.isGoogleNews ? theme.color(.airActionRed) : theme.brand)
                                    }
                                    Text(channel.name)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(theme.contentLabel)
                                    Spacer()
                                    Image(systemName: news.selectedSourceIDs.contains(channel.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundStyle(news.selectedSourceIDs.contains(channel.id) ? theme.brand : theme.contentTertiary)
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("channel.\(channel.id)")
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .onDisappear { news.persistSelection() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("新闻频道")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("已选 \(news.selectedSourceIDs.count) 个频道")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(theme.brand.opacity(0.10), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }
}

// MARK: - 文章

@MainActor
final class NewsTranslationCache {
    static let shared = NewsTranslationCache()
    private var cache: [String: (String, String)] = [:]

    func value(articleID: String, target: String) -> (String, String)? {
        cache["\(articleID)#\(target)"]
    }

    func store(articleID: String, target: String, title: String, body: String) {
        cache["\(articleID)#\(target)"] = (title, body)
    }

    func clear(articleID: String) {
        cache = cache.filter { !$0.key.hasPrefix(articleID + "#") }
    }
}

struct NewsArticleView: View {
    let articleID: String

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var news: NewsStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @State private var targetLanguage: AirLanguage = AirLanguage.language(for: "zh-Hans") ?? .auto
    @State private var translatedTitle: String?
    @State private var translatedBody: String?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showLanguagePicker = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?

    private var article: NewsArticle? { news.article(id: articleID) }

    var body: some View {
        ZStack {
            AirBackgroundView()
            if let article {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        header(article)
                        hero(article)
                        articleContent(article)
                        Color.clear.frame(height: 40)
                    }
                }
            } else {
                AirEmptyState(icon: "newspaper", title: "文章不存在", message: "这篇新闻可能已被移除。", actionTitle: "返回") { dismiss() }
            }
        }
        .airToast($toast)
        .onAppear { initialize() }
        .sheet(isPresented: $showLanguagePicker) {
            LanguageSelectionSheet(title: "翻译成", selection: $targetLanguage, allowsAuto: false)
                .onDisappear { reload() }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
    }

    private func header(_ article: NewsArticle) -> some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            Text(article.source)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .lineLimit(1)
            Spacer()
            Button {
                if let url = article.url.isEmpty ? nil : URL(string: article.url) {
                    shareItems = [url]
                } else {
                    shareItems = ["\(article.displayTitle)\n\n\(article.summary)\n\n来自 \(article.source)"]
                }
                showShare = true
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
    }

    private func hero(_ article: NewsArticle) -> some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(article.gradient)
                .frame(height: 190)
            Image(systemName: article.imageSymbol)
                .font(.system(size: 62, weight: .light))
                .foregroundStyle(.white.opacity(0.35))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(24)
            LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .frame(height: 190)
            VStack(alignment: .leading, spacing: 6) {
                Text(DateFormatters.article.string(from: article.publishedAt))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.75))
                HStack(spacing: 8) {
                    Button {
                        showLanguagePicker = true
                        AnalyticsService.shared.log("News_tap_Change_Language")
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "globe").font(.system(size: 9))
                            Text(targetLanguage.displayName).font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    if isLoading {
                        ProgressView().tint(.white).scaleEffect(0.7)
                    }
                }
            }
            .padding(16)
        }
        .padding(.horizontal, 20)
    }

    private func articleContent(_ article: NewsArticle) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(translatedTitle ?? article.title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.contentLabel)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button {
                    let body = translatedBody ?? article.body
                    guard !body.isBlank else { return }
                    if synthesizer.isSpeaking { synthesizer.stop() }
                    else {
                        synthesizer.speak(text: body, language: targetLanguage)
                        AnalyticsService.shared.log("News_Article_Play")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: synthesizer.isSpeaking ? "stop.fill" : "play.fill")
                        Text(synthesizer.isSpeaking ? "停止朗读" : "朗读全文")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.brand.opacity(0.10), in: Capsule())
                }
                .buttonStyle(.plain)
                Text("\(article.body.count) 字 · 原文 \(article.languageCode)")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentTertiary)
                Spacer()
            }

            if let errorMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(errorMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(theme.danger)
                    Button("重试") { reload() }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.brand)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text(translatedBody ?? article.body)
                .font(.system(size: 16))
                .foregroundStyle(theme.contentLabel)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            Text(AIService.generalDisclaimer)
                .font(.system(size: 9))
                .foregroundStyle(theme.contentTertiary)
                .padding(.top, 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    private func initialize() {
        if let article {
            if let stored = AirLanguage.language(for: article.languageCode),
               stored.code == settings.targetLanguage.code {
                targetLanguage = stored.code.hasPrefix("zh") ? (AirLanguage.language(for: "en") ?? .auto) : (AirLanguage.language(for: "zh-Hans") ?? .auto)
            } else {
                targetLanguage = settings.targetLanguage
            }
        }
        reload()
    }

    private func reload() {
        guard let article else { return }
        let body = article.body.trimmed
        guard !body.isEmpty else {
            errorMessage = "文章内容为空，请稍后再试。"
            return
        }
        if let cached = NewsTranslationCache.shared.value(articleID: article.id, target: targetLanguage.code) {
            translatedTitle = cached.0
            translatedBody = cached.1
            errorMessage = nil
            return
        }
        isLoading = true
        errorMessage = nil
        translatedTitle = nil
        translatedBody = nil
        let sourceCode = article.languageCode
        let target = targetLanguage
        Task {
            do {
                let titleOutput = try await TranslationEngine.shared.translate(text: article.title,
                                                                                source: AirLanguage.language(for: sourceCode) ?? .auto,
                                                                                target: target,
                                                                                model: .all[0])
                let bodyOutput = try await TranslationEngine.shared.translate(text: body,
                                                                               source: AirLanguage.language(for: sourceCode) ?? .auto,
                                                                               target: target,
                                                                               model: .all[0])
                await MainActor.run {
                    isLoading = false
                    translatedTitle = titleOutput.targetText
                    translatedBody = bodyOutput.targetText
                    NewsTranslationCache.shared.store(articleID: article.id,
                                                      target: target.code,
                                                      title: titleOutput.targetText,
                                                      body: bodyOutput.targetText)
                    news.updateArticle(id: article.id, title: titleOutput.targetText, body: bodyOutput.targetText)
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorMessage = (error as? LocalizedError)?.errorDescription ?? "翻译失败，请重试。"
                }
            }
        }
    }
}
