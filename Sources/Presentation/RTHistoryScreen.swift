// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit

struct RTHistoryScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtShowsFavoritesOnly: Bool

    @State private var rtFavoritesOnly: Bool
    @State private var rtSearch = ""
    @State private var rtSelecting = false
    @State private var rtSelected: Set<UUID> = []
    @State private var rtShareItem: RTShareItem?
    @State private var rtShowDeleteAll = false
    @State private var rtPendingDelete: RTRecord?
    @State private var rtShowDeleteOne = false
    @State private var rtShowDeleteSelected = false

    init(rtShowsFavoritesOnly: Bool) {
        self.rtShowsFavoritesOnly = rtShowsFavoritesOnly
        _rtFavoritesOnly = State(initialValue: rtShowsFavoritesOnly)
    }

    private var rtRecords: [RTRecord] {
        var rtValues = rtEnvironment.rtSnapshot.rtRecords
        if rtFavoritesOnly { rtValues = rtValues.filter(\.rtIsFavorite) }
        let rtQuery = rtSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rtQuery.isEmpty {
            rtValues = rtValues.filter {
                $0.rtSourceText.localizedCaseInsensitiveContains(rtQuery)
                    || $0.rtTargetText.localizedCaseInsensitiveContains(rtQuery)
            }
        }
        return rtValues.sorted { $0.rtCreatedAt > $1.rtCreatedAt }
    }

    private var rtSelectedRecords: [RTRecord] {
        rtEnvironment.rtSnapshot.rtRecords.filter { rtSelected.contains($0.id) }
    }

    private var rtEmptyTitle: String {
        if rtFavoritesOnly { return "收藏的翻译会出现在这里" }
        if !rtSearch.isEmpty { return "没有找到匹配的内容" }
        return "创建第一条翻译后会出现在这里"
    }

    private var rtEmptyDetail: String {
        if rtFavoritesOnly { return "在翻译结果或历史记录中点击收藏，即可随时回看。" }
        if !rtSearch.isEmpty { return "检查拼写，或换一个关键词再试。" }
        return "从文本、相机或语音翻译开始，记录会自动保存。"
    }

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            if rtRecords.isEmpty {
                rtEmptyState
            } else {
                rtList
            }
        }
        .navigationTitle(rtShowsFavoritesOnly ? "收藏" : "历史")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !rtRecords.isEmpty {
                    Button(rtSelecting ? "完成" : "选择") {
                        rtSelecting.toggle()
                        if !rtSelecting { rtSelected.removeAll() }
                    }
                }
            }
        }
        .searchable(text: $rtSearch, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索原文或译文")
        .safeAreaInset(edge: .top) {
            if !rtShowsFavoritesOnly {
                Picker("分类", selection: $rtFavoritesOnly) {
                    Text("历史").tag(false)
                    Text("收藏").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(rtTheme.rtBackgroundGradient)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if rtSelecting {
                rtSelectionToolbar
            }
        }
        .confirmationDialog("删除这条翻译？", isPresented: $rtShowDeleteOne, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let rtPendingDelete { rtEnvironment.rtDeleteRecord(rtPendingDelete) }
                rtPendingDelete = nil
            }
            Button("取消", role: .cancel) { rtPendingDelete = nil }
        }
        .confirmationDialog("删除选中的翻译？", isPresented: $rtShowDeleteSelected, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                let rtValues = rtSelectedRecords
                rtSelected.removeAll()
                rtSelecting = false
                for rtRecord in rtValues { rtEnvironment.rtDeleteRecord(rtRecord) }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog("清空全部历史？", isPresented: $rtShowDeleteAll, titleVisibility: .visible) {
            Button("清空", role: .destructive) {
                rtEnvironment.rtClearHistory()
                rtSelected.removeAll()
                rtSelecting = false
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作不可撤销，收藏记录也会一并删除。")
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: rtItem.rtURL.map { [$0] } ?? [rtItem.rtText])
        }
    }

    private var rtList: some View {
        List {
            ForEach(rtRecords) { rtRecord in
                if rtSelecting {
                    Button {
                        if rtSelected.contains(rtRecord.id) { rtSelected.remove(rtRecord.id) }
                        else { rtSelected.insert(rtRecord.id) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: rtSelected.contains(rtRecord.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(rtSelected.contains(rtRecord.id) ? rtTheme.rtColor(.rtAction) : rtTheme.rtSecondaryText)
                            RTHistoryRow(rtRecord: rtRecord)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    NavigationLink(value: RTRoute.rtReading(rtRecord.id)) {
                        RTHistoryRow(rtRecord: rtRecord)
                    }
                    .listRowBackground(rtTheme.rtCard)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            rtPendingDelete = rtRecord
                            rtShowDeleteOne = true
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            rtEnvironment.rtToggleFavorite(rtRecord)
                        } label: {
                            Label(rtRecord.rtIsFavorite ? "取消收藏" : "收藏", systemImage: rtRecord.rtIsFavorite ? "heart.slash" : "heart")
                        }
                        .tint(Color.rtHex("#F5A623"))
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(rtTheme.rtBackgroundGradient)
    }

    private var rtEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: rtFavoritesOnly ? "heart" : "clock.arrow.circlepath")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(rtTheme.rtColor(.rtAction).opacity(0.55))
                .frame(width: 96, height: 96)
                .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.08)))
            Text(rtEmptyTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .multilineTextAlignment(.center)
            Text(rtEmptyDetail)
                .font(.system(size: 13))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            if !rtShowsFavoritesOnly {
                Button("开始翻译") {
                    rtEnvironment.rtPath = [.rtTranslate]
                }
                .buttonStyle(RTPrimaryButtonStyle())
                .frame(width: 200)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var rtSelectionToolbar: some View {
        HStack(spacing: 8) {
            Text("已选 \(rtSelected.count) 项")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(rtTheme.rtSecondaryText)
            Spacer()
            Button {
                rtExportSelected()
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("导出选中")
            .disabled(rtSelected.isEmpty)
            Button {
                if rtSelected.isEmpty { rtShowDeleteAll = true } else { rtShowDeleteSelected = true }
            } label: {
                Image(systemName: "trash")
            }
            .accessibilityLabel(rtSelected.isEmpty ? "删除全部" : "删除选中")
            Button {
                rtEnvironment.rtPath = [.rtTranslate]
            } label: {
                Image(systemName: "plus.bubble")
            }
            .accessibilityLabel("新建翻译")
            Button("取消") {
                rtSelecting = false
                rtSelected.removeAll()
            }
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(rtTheme.rtColor(.rtAction))
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background(.ultraThinMaterial)
    }

    private func rtExportSelected() {
        let rtValues = rtSelectedRecords
        guard !rtValues.isEmpty else {
            rtEnvironment.rtShowToast("请先选择要导出的翻译")
            return
        }
        let rtTitle = rtFavoritesOnly ? "收藏翻译" : "历史翻译"
        if let rtURL = RTPDFExporter.rtMakePDF(rtRecords: rtValues, rtLanguagePairTitle: rtTitle) {
            rtShareItem = RTShareItem(rtText: rtURL.absoluteString, rtURL: rtURL)
        } else {
            rtEnvironment.rtShowToast("PDF 导出失败")
        }
    }
}

private struct RTHistoryRow: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtRecord: RTRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage)) - \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Spacer()
                Text(rtRecord.rtOrigin.rtTitle)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.8))
                if rtRecord.rtIsFavorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.rtHex("#F5A623"))
                }
            }
            Text(rtRecord.rtSourceText)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .lineLimit(2)
            Text(rtRecord.rtTargetText)
                .font(.system(size: 14))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .lineLimit(2)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTReadingScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    @Environment(\.colorScheme) private var rtColorScheme
    let rtRecordID: UUID
    @State private var rtShowDelete = false
    @State private var rtShareItem: RTShareItem?
    @State private var rtExpandedSource = false
    @State private var rtMeaning: String?

    private var rtRecord: RTRecord? {
        rtEnvironment.rtSnapshot.rtRecords.first { $0.id == rtRecordID }
    }

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            if let rtRecord {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        rtReadingCard(rtRecord)
                        if !(rtRecord.rtTransliteration ?? "").isEmpty {
                            rtDetailCard(rtTitle: "音译", rtText: rtRecord.rtTransliteration ?? "", rtIcon: "textformat.abc")
                        }
                        if let rtMeaning, !rtMeaning.isEmpty {
                            rtDetailCard(rtTitle: "含义", rtText: rtMeaning, rtIcon: "book.closed")
                        }
                        HStack(spacing: 10) {
                            RTToolbarButton(rtIcon: "doc.on.doc", rtTitle: "复制") {
                                UIPasteboard.general.string = rtRecord.rtTargetText
                                rtEnvironment.rtShowToast("已复制译文")
                            }
                            RTToolbarButton(rtIcon: rtRecord.rtIsFavorite ? "heart.fill" : "heart", rtTitle: rtRecord.rtIsFavorite ? "已收藏" : "收藏") {
                                rtEnvironment.rtToggleFavorite(rtRecord)
                            }
                            RTToolbarButton(rtIcon: "square.and.arrow.up", rtTitle: "分享") {
                                rtShareItem = RTShareItem(rtText: "\(rtRecord.rtSourceText) \(rtRecord.rtTargetText)\n\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage))\n\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))")
                            }
                            RTToolbarButton(rtIcon: "doc.richtext", rtTitle: "PDF") {
                                if let rtURL = RTPDFExporter.rtMakePDF(
                                    rtRecords: [rtRecord],
                                    rtLanguagePairTitle: "\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage)) - \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))"
                                ) {
                                    rtShareItem = RTShareItem(rtText: rtURL.absoluteString, rtURL: rtURL)
                                }
                            }
                            RTToolbarButton(rtIcon: "trash", rtTitle: "删除") {
                                rtShowDelete = true
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(rtTheme.rtCard))
                    }
                    .padding(18)
                }
            } else {
                Text("这条记录已不存在")
                    .font(.system(size: 15))
                    .foregroundStyle(rtTheme.rtSecondaryText)
            }
        }
        .navigationTitle("阅读模式")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("删除这条翻译？", isPresented: $rtShowDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let rtRecord {
                    rtEnvironment.rtDeleteRecord(rtRecord)
                    rtDismiss()
                }
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: rtItem.rtURL.map { [$0] } ?? [rtItem.rtText])
        }
        .task {
            guard let rtRecord, rtEnvironment.rtPreferences.rtPreferences.rtAI.rtContextualization else { return }
            let rtText = rtRecord.rtSourceText
            let rtTarget = rtRecord.rtTargetLanguage
            if let rtEntries = try? await rtEnvironment.rtAI.rtContextualInfo(
                rtText: rtText,
                rtTargetLanguage: rtTarget,
                rtCategory: .rtMeaning,
                rtPaid: rtEnvironment.rtIsPremium
            ) {
                rtMeaning = rtEntries.first?.rtDetail
            }
        }
    }

    private func rtReadingCard(_ rtRecord: RTRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("原文")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Spacer()
                Text(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
            }
            Text(rtRecord.rtSourceText)
                .font(.system(size: 18))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(rtTheme.rtSeparator)
            HStack {
                Text("译文")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Text(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
                Spacer()
                Button {
                    rtEnvironment.rtTTS.rtSpeak(rtRecord.rtTargetText, rtLanguageCode: rtRecord.rtTargetLanguage)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
                }
                .accessibilityLabel("朗读译文")
            }
            Text(rtRecord.rtTargetText)
                .font(.system(size: 20))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(rtTheme.rtCard)
        )
    }

    private func rtDetailCard(rtTitle: String, rtText: String, rtIcon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: rtIcon)
                Text(rtTitle)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(rtTheme.rtSecondaryText)
            Text(rtText)
                .font(.system(size: 14))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(rtTheme.rtCard))
    }
}
