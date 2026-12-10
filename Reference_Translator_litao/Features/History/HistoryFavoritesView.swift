import SwiftUI
import UIKit

enum HistoryTab {
    case history
    case favorites
}

struct HistoryFavoritesView: View {
    var initialTab: HistoryTab = .history

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var appState: AppState

    @State private var tab: HistoryTab = .history
    @State private var searchText = ""
    @State private var isSelecting = false
    @State private var selected = Set<String>()
    @State private var showDeleteAll = false
    @State private var showDeleteSelected = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?

    private var filteredRecords: [TranslationRecord] {
        history.search(searchText, favoritesOnly: tab == .favorites)
    }

    private var allSelected: Bool {
        !filteredRecords.isEmpty && selected.count == filteredRecords.count
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                tabBar
                searchBar
                if filteredRecords.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isSelecting { multiSelectBar }
        }
        .airToast($toast)
        .onAppear {
            tab = initialTab
            AnalyticsService.shared.log("History_Open", ["tab": initialTab == .history ? "history" : "favorites"])
        }
        .onChange(of: tab) { _ in
            selected.removeAll()
            AnalyticsService.shared.log("History_Tab_Changed")
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .alert("删除全部记录", isPresented: $showDeleteAll) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                history.deleteAll()
                toast = "已清空历史记录"
            }
        } message: {
            Text("确定要删除全部翻译记录吗？此操作无法撤销。")
        }
        .alert("删除选中项", isPresented: $showDeleteSelected) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                history.delete(ids: selected)
                selected.removeAll()
                isSelecting = false
                toast = "已删除选中记录"
            }
        } message: {
            Text("确定要删除选中的 \(selected.count) 条记录吗？")
        }
    }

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
                Text("历史与收藏")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("\(history.records.count) 条记录 · 仅保存在本机")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            if isSelecting {
                Button("取消") {
                    withAnimation { isSelecting = false; selected.removeAll() }
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.contentSecondary)
            } else {
                Menu {
                    Button {
                        withAnimation { isSelecting = true }
                    } label: { Label("选择", systemImage: "checkmark.circle") }
                    Button {
                        exportAll()
                    } label: { Label("导出全部", systemImage: "square.and.arrow.up") }
                    Button(role: .destructive) {
                        showDeleteAll = true
                    } label: { Label("删除全部", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var tabBar: some View {
        AirSegmentedControl(items: ["历史记录", "收藏"], selection: Binding(
            get: { tab == .history ? 0 : 1 },
            set: { tab = $0 == 0 ? .history : .favorites }
        ))
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private var searchBar: some View {
        AirSearchBar(text: $searchText, placeholder: "搜索原文、译文或语言")
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
    }

    private var list: some View {
        List {
            ForEach(filteredRecords) { record in
                row(record)
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            history.delete(id: record.id)
                            selected.remove(record.id)
                            toast = "已删除记录"
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            history.toggleFavorite(record)
                            Haptics.light()
                        } label: {
                            Label(record.isFavorite ? "取消收藏" : "收藏", systemImage: record.isFavorite ? "star.slash" : "star")
                        }
                        .tint(.orange)
                    }
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = record.targetText
                            toast = "已复制译文"
                        } label: { Label("复制译文", systemImage: "doc.on.doc") }
                        Button {
                            shareItems = [shareText(record)]
                            showShare = true
                        } label: { Label("分享", systemImage: "square.and.arrow.up") }
                        Button(role: .destructive) {
                            history.delete(id: record.id)
                        } label: { Label("删除", systemImage: "trash") }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .animation(.easeInOut, value: filteredRecords.count)
    }

    private func row(_ record: TranslationRecord) -> some View {
        Button {
            if isSelecting {
                toggleSelection(record.id)
            } else {
                appState.open(.readingMode(record.id))
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                if isSelecting {
                    Image(systemName: selected.contains(record.id) ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(selected.contains(record.id) ? theme.brand : theme.contentTertiary)
                        .padding(.top, 2)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(record.languagePairTitle)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.contentSecondary)
                        Text("· \(record.sourceKindTitle)")
                            .font(.system(size: 9))
                            .foregroundStyle(theme.contentTertiary)
                        Spacer()
                        Text(DateFormatters.relative(record.dateCreate))
                            .font(.system(size: 9))
                            .foregroundStyle(theme.contentTertiary)
                        if record.isFavorite {
                            Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(theme.warning)
                        }
                    }
                    Text(record.sourceSnippet)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.contentLabel)
                        .lineLimit(2)
                    Text(record.targetSnippet)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .lineLimit(2)
                }
            }
            .padding(13)
            .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected.contains(record.id) ? theme.brand.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack {
            Spacer()
            if !searchText.isBlank {
                AirEmptyState(icon: "magnifyingglass",
                              title: "没有找到匹配的记录",
                              message: "请检查拼写，或尝试新的搜索。")
            } else if tab == .favorites {
                AirEmptyState(icon: "star",
                              title: "您收藏的翻译会显示在这里。",
                              message: "在翻译结果或历史记录中点击星标即可收藏。",
                              actionTitle: "去翻译") {
                    appState.open(.translate)
                }
            } else {
                AirEmptyState(icon: "clock.arrow.circlepath",
                              title: "创建第一条翻译后，它会显示在这里。",
                              message: "文本、语音、相机与 AR 的翻译记录都会自动保存。",
                              actionTitle: "开始翻译") {
                    appState.open(.translate)
                }
            }
            Spacer()
        }
    }

    private var multiSelectBar: some View {
        HStack(spacing: 0) {
            multiButton(icon: "square.and.arrow.up", title: "导出选中", enabled: !selected.isEmpty) {
                exportSelected()
            }
            multiButton(icon: "trash", title: "删除选中", enabled: !selected.isEmpty) {
                showDeleteSelected = true
            }
            multiButton(icon: "plus.bubble", title: "新建翻译", enabled: true) {
                appState.open(.translate)
            }
            multiButton(icon: "xmark", title: "关闭", enabled: true) {
                dismiss()
            }
            multiButton(icon: "xmark.circle", title: "取消", enabled: true) {
                withAnimation { isSelecting = false; selected.removeAll() }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Rectangle().fill(theme.separator.opacity(0.3)).frame(height: 0.5) }
    }

    private func multiButton(icon: String, title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                Text(title).font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(enabled ? theme.contentLabel : theme.contentTertiary)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func toggleSelection(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
        Haptics.selection()
    }

    private func exportAll() {
        let records = tab == .favorites ? history.favorites() : history.records
        guard !records.isEmpty else {
            toast = "没有可导出的记录"
            return
        }
        if let url = PDFExporter.export(records: records, title: "翻译记录") {
            shareItems = [url]
            showShare = true
            AnalyticsService.shared.log("History_Export_All", ["count": records.count])
        } else {
            toast = "导出失败，请重试"
        }
    }

    private func exportSelected() {
        let records = history.records.filter { selected.contains($0.id) }
        guard !records.isEmpty else { return }
        if let url = PDFExporter.export(records: records, title: "选中的翻译") {
            shareItems = [url]
            showShare = true
            AnalyticsService.shared.log("History_Export_Selected", ["count": records.count])
        } else {
            toast = "导出失败，请重试"
        }
    }

    private func shareText(_ record: TranslationRecord) -> String {
        "\(record.sourceText) \(record.targetText)\n\(record.sourceLanguage?.displayName ?? "")\n\(record.targetLanguage?.displayName ?? "")\n\n由翻译软件生成"
    }
}

// MARK: - 阅读模式

struct ReadingModeView: View {
    let recordID: String

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var synthesizer: SpeechSynthesizer
    @EnvironmentObject private var settings: SettingsStore

    @State private var showDelete = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var meaning: String?
    @State private var meaningLoading = false
    @State private var toast: String?

    private var record: TranslationRecord? { history.record(id: recordID) }

    var body: some View {
        ZStack {
            AirBackgroundView()
            if let record {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        topBar(record)
                        sourceSection(record)
                        targetSection(record)
                        if let meaning {
                            meaningSection(meaning)
                        } else if meaningLoading {
                            HStack(spacing: 8) {
                                ProgressView().scaleEffect(0.6)
                                Text("正在加载含义…").font(.system(size: 11)).foregroundStyle(theme.contentSecondary)
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 14)
                        }
                        actionBar(record)
                            .padding(.top, 18)
                        Text(AIService.generalDisclaimer)
                            .font(.system(size: 9))
                            .foregroundStyle(theme.contentTertiary)
                            .padding(.horizontal, 20)
                            .padding(.top, 18)
                    }
                    .padding(.bottom, 40)
                }
            } else {
                AirEmptyState(icon: "doc.text.magnifyingglass", title: "记录不存在", message: "这条翻译可能已被删除。", actionTitle: "返回") {
                    dismiss()
                }
            }
        }
        .airToast($toast)
        .onAppear { loadMeaning() }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .alert("删除这条记录", isPresented: $showDelete) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                history.delete(id: recordID)
                dismiss()
            }
        } message: {
            Text("删除后无法恢复。")
        }
    }

    private func topBar(_ record: TranslationRecord) -> some View {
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
                Text(record.languagePairTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                Text(DateFormatters.article.string(from: record.dateCreate))
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button {
                history.toggleFavorite(record)
                Haptics.light()
            } label: {
                Image(systemName: record.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(record.isFavorite ? theme.warning : theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            Menu {
                Button {
                    shareItems = [shareText(record)]
                    showShare = true
                } label: { Label("分享", systemImage: "square.and.arrow.up") }
                Button {
                    if let url = PDFExporter.export(single: record) {
                        shareItems = [url]
                        showShare = true
                    } else {
                        toast = "导出失败，请重试"
                    }
                } label: { Label("导出 PDF", systemImage: "doc.richtext") }
                Button(role: .destructive) { showDelete = true } label: { Label("删除", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private func sourceSection(_ record: TranslationRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(record.sourceLanguage?.flag ?? "🌐")
                Text(record.sourceLanguage?.displayName ?? "源语言")
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(theme.contentSecondary)
            Text(record.sourceText)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(theme.contentSecondary)
                .lineSpacing(5)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
    }

    private func targetSection(_ record: TranslationRecord) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(record.targetLanguage?.flag ?? "🌐")
                Text(record.targetLanguage?.displayName ?? "目标语言")
                    .font(.system(size: 11, weight: .semibold))
                Spacer()
                Button {
                    if synthesizer.isSpeaking { synthesizer.stop() }
                    else if let language = record.targetLanguage {
                        synthesizer.speak(text: record.targetText, language: language)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: synthesizer.isSpeaking ? "stop.fill" : "play.fill")
                        Text(synthesizer.isSpeaking ? "停止" : "朗读")
                    }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(theme.brand.opacity(0.10), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(theme.contentSecondary)

            Text(record.targetText)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .lineSpacing(6)
                .textSelection(.enabled)
            if let transliteration = record.targetTransliteration, !transliteration.isBlank {
                Text(transliteration)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.contentSecondary)
            }
        }
        .padding(18)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(theme.separator.opacity(0.25)))
        .padding(.horizontal, 20)
    }

    private func meaningSection(_ meaning: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("含义")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.contentTertiary)
            Text(meaning)
                .font(.system(size: 13))
                .foregroundStyle(theme.contentSecondary)
                .lineSpacing(3)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }

    private func actionBar(_ record: TranslationRecord) -> some View {
        HStack(spacing: 0) {
            readingAction(icon: "doc.on.doc", title: "复制") {
                UIPasteboard.general.string = record.targetText
                toast = "已复制译文"
            }
            readingAction(icon: record.isFavorite ? "star.fill" : "star", title: record.isFavorite ? "已收藏" : "收藏") {
                history.toggleFavorite(record)
            }
            readingAction(icon: "trash", title: "删除") { showDelete = true }
            readingAction(icon: "square.and.arrow.up", title: "分享") {
                shareItems = [shareText(record)]
                showShare = true
            }
            readingAction(icon: "xmark", title: "关闭") { dismiss() }
        }
        .padding(.horizontal, 14)
    }

    private func readingAction(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                Text(title).font(.system(size: 9))
            }
            .foregroundStyle(theme.contentSecondary)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func loadMeaning() {
        guard settings.isAiContextualizationEnabled, let record else { return }
        guard meaning == nil, !meaningLoading else { return }
        meaningLoading = true
        Task {
            do {
                let section = try await AIService.shared.contextualSection(category: .meaning,
                                                                           sourceText: record.sourceText,
                                                                           targetText: record.targetText,
                                                                           sourceLanguage: record.sourceLanguage ?? .auto,
                                                                           targetLanguage: record.targetLanguage ?? .auto,
                                                                           isPro: true)
                await MainActor.run {
                    meaningLoading = false
                    if let row = section.rows.first, row.columns.count > 1 {
                        meaning = row.columns[1]
                        history.updateMeaning(id: record.id, meaning: row.columns[1])
                    }
                }
            } catch {
                await MainActor.run { meaningLoading = false }
            }
        }
    }

    private func shareText(_ record: TranslationRecord) -> String {
        var parts: [String] = ["\(record.sourceText) \(record.targetText)"]
        if let source = record.sourceLanguage?.displayName { parts.append(source) }
        if let target = record.targetLanguage?.displayName { parts.append(target) }
        parts.append("")
        parts.append("由翻译软件生成")
        return parts.joined(separator: "\n")
    }
}
