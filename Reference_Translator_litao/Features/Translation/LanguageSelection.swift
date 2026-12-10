import SwiftUI

// MARK: - 语言选择

struct LanguageSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager

    let title: String
    @Binding var selection: AirLanguage
    var allowsAuto: Bool = false

    @State private var searchText = ""

    private var languages: [AirLanguage] {
        let base = allowsAuto ? AirLanguage.translationSupportedWithAuto : AirLanguage.translationSupported
        guard !searchText.trimmed.isEmpty else { return base }
        let query = searchText.trimmed
        return base.filter {
            $0.displayName.localizedCaseInsensitiveContains(query) ||
            $0.englishName.localizedCaseInsensitiveContains(query) ||
            $0.nativeName.localizedCaseInsensitiveContains(query) ||
            $0.code.localizedCaseInsensitiveContains(query)
        }
    }

    private var popular: [AirLanguage] {
        guard searchText.trimmed.isEmpty else { return [] }
        return languages.filter { language in
            AirLanguage.popular.contains(language) && language.code != selection.code
        }
    }

    private var remaining: [AirLanguage] {
        if searchText.trimmed.isEmpty {
            return languages.filter { !AirLanguage.popular.contains($0) && $0.code != selection.code }
        }
        return languages.filter { $0.code != selection.code }
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                AirSearchBar(text: $searchText, placeholder: "搜索语言")
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if !popular.isEmpty {
                            sectionTitle("常用语言")
                            ForEach(popular) { language in
                                row(language)
                            }
                        }
                        if !remaining.isEmpty {
                            sectionTitle(searchText.isEmpty ? "全部语言" : "搜索结果")
                            ForEach(remaining) { language in
                                row(language)
                            }
                        }
                        if languages.isEmpty {
                            AirEmptyState(icon: "magnifyingglass", title: "没有找到相关语言", message: "换一个关键词试试。")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(theme.contentLabel)
                Text("选择后立即生效").font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button("关闭") { dismiss() }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.brand)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.contentSecondary)
            .padding(.top, 12)
            .padding(.bottom, 6)
    }

    private func row(_ language: AirLanguage) -> some View {
        Button {
            selection = language
            Haptics.selection()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Text(language.flag).font(.system(size: 24))
                VStack(alignment: .leading, spacing: 2) {
                    Text(language.displayName).font(.system(size: 16, weight: .medium)).foregroundStyle(theme.contentLabel)
                    if language.isAuto {
                        Text("根据输入内容自动识别").font(.system(size: 11)).foregroundStyle(theme.contentTertiary)
                    }
                }
                Spacer()
                if language.code == selection.code {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(theme.brand)
                }
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(language.code == selection.code ? theme.brand.opacity(0.08) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 语言对头部

struct LanguagesHeaderBar: View {
    @EnvironmentObject private var theme: ThemeManager
    let source: AirLanguage
    let target: AirLanguage
    var onSourceTap: () -> Void
    var onTargetTap: () -> Void
    var onSwap: () -> Void
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onSourceTap) {
                HStack(spacing: 5) {
                    Text(source.flag).font(.system(size: 15))
                    Text(source.displayName)
                        .font(.system(size: compact ? 13 : 15, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.contentTertiary)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, compact ? 7 : 9)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.separator.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button(action: onSwap) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.brand)
                    .frame(width: compact ? 30 : 34, height: compact ? 30 : 34)
                    .background(theme.brand.opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("交换语言")

            Button(action: onTargetTap) {
                HStack(spacing: 5) {
                    Text(target.flag).font(.system(size: 15))
                    Text(target.displayName)
                        .font(.system(size: compact ? 13 : 15, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.contentTertiary)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, compact ? 7 : 9)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(theme.separator.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
    }
}

// MARK: - 模型选择

struct ModelSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var appState: AppState

    @State private var selected: TranslationAIModel = .all[0]

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("选择翻译模型").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.contentLabel)
                        Text("模型会按你的选择应用到翻译页").font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
                    }
                    Spacer()
                    Button("关闭") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.brand)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 14)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(TranslationAIModel.all) { model in
                            Button {
                                if model.isPremium && !store.isPro {
                                    appState.showPaywall(PaywallContext(source: .feature, featureTitle: "专业翻译模型"))
                                    return
                                }
                                selected = model
                                settings.translationModelID = model.id
                                Haptics.selection()
                                dismiss()
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: model.systemImage)
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(theme.brand)
                                        .frame(width: 44, height: 44)
                                        .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(model.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.contentLabel)
                                            if model.isPremium {
                                                Text("会员").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                                    .background(theme.brand, in: Capsule())
                                            }
                                        }
                                        Text(model.subtitle).font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
                                    }
                                    Spacer()
                                    if model.id == settings.translationModelID {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.brand).font(.system(size: 19))
                                    }
                                }
                                .padding(14)
                                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(model.id == settings.translationModelID ? theme.brand.opacity(0.5) : Color.clear, lineWidth: 1.2)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        Text("高级模型由会员解锁；所有模型均在设备端完成演示翻译。")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.contentTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            selected = TranslationAIModel.model(for: settings.translationModelID)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - 结果占位

struct TranslationSkeleton: View {
    @EnvironmentObject private var theme: ThemeManager
    @State private var animate = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 5).fill(theme.inputFill).frame(width: 90, height: 12)
            RoundedRectangle(cornerRadius: 6).fill(theme.inputFill).frame(height: 18)
            RoundedRectangle(cornerRadius: 6).fill(theme.inputFill).frame(width: 220, height: 18)
            RoundedRectangle(cornerRadius: 6).fill(theme.inputFill).frame(width: 160, height: 18)
        }
        .opacity(animate ? 0.45 : 1)
        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: animate)
        .onAppear { animate = true }
    }
}
