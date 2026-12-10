import SwiftUI

struct OfflineLanguagesView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore

    @State private var downloading: Set<String> = []
    @State private var toast: String?
    @State private var showDeleteAll = false

    private var languages: [AirLanguage] {
        AirLanguage.translationSupported
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "离线语言包", subtitle: "已下载 \(settings.downloadedOfflineLanguageCodes.count) 种语言") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(theme.brand)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("下载后无需网络").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentLabel)
                                Text("离线翻译使用端上引擎，下载语言包后可在飞行模式下使用。").font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(theme.brand.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        VStack(spacing: 0) {
                            ForEach(Array(languages.enumerated()), id: \.offset) { index, language in
                                row(language)
                                if index < languages.count - 1 { AirDivider(inset: 54) }
                            }
                        }
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        if !settings.downloadedOfflineLanguageCodes.isEmpty {
                            Button(role: .destructive) {
                                showDeleteAll = true
                            } label: {
                                Text("删除全部离线语言包")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.danger)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        Text("离线语言包占用少量存储空间，可随时删除。")
                            .font(.system(size: 9))
                            .foregroundStyle(theme.contentTertiary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                }
            }
        }
        .airToast($toast)
        .alert("删除全部离线语言包", isPresented: $showDeleteAll) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                settings.downloadedOfflineLanguageCodes.removeAll()
                toast = "已删除全部离线语言包"
            }
        } message: {
            Text("删除后离线翻译将不可用，联网后可重新下载。")
        }
    }

    private func row(_ language: AirLanguage) -> some View {
        let downloaded = settings.downloadedOfflineLanguageCodes.contains(language.code)
        let isDownloading = downloading.contains(language.code)
        return HStack(spacing: 12) {
            Text(language.flag).font(.system(size: 22))
            VStack(alignment: .leading, spacing: 2) {
                Text(language.displayName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.contentLabel)
                Text(downloaded ? "已下载 · 可离线使用" : (isDownloading ? "正在下载…" : "未下载"))
                    .font(.system(size: 10))
                    .foregroundStyle(downloaded ? theme.success : theme.contentTertiary)
            }
            Spacer()
            if isDownloading {
                ProgressView().scaleEffect(0.7)
            } else if downloaded {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.success).font(.system(size: 18))
                    Button {
                        settings.downloadedOfflineLanguageCodes.remove(language.code)
                        toast = "已删除\(language.displayName)离线包"
                    } label: {
                        Image(systemName: "trash").font(.system(size: 13)).foregroundStyle(theme.danger)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    download(language)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle").font(.system(size: 12))
                        Text("下载").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.brand.opacity(0.09), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func download(_ language: AirLanguage) {
        guard !downloading.contains(language.code) else { return }
        downloading.insert(language.code)
        Task {
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            await MainActor.run {
                downloading.remove(language.code)
                settings.downloadedOfflineLanguageCodes.insert(language.code)
                toast = "\(language.displayName)离线包已下载"
                Haptics.success()
            }
        }
    }
}
