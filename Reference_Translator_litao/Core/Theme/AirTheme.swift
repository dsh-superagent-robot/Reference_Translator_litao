import SwiftUI
import UIKit

// MARK: - 主题标识

enum AirThemeID: String, CaseIterable, Identifiable {
    case standard
    case tangerine

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "经典蓝"
        case .tangerine: return "蜜橙"
        }
    }

    var subtitle: String {
        switch self {
        case .standard: return "清爽、克制的品牌蓝"
        case .tangerine: return "温暖、明亮的品牌橙"
        }
    }

    var brandHex: String {
        switch self {
        case .standard: return "007AFF"
        case .tangerine: return "FF8D28"
        }
    }

    var swatchHexes: [String] {
        switch self {
        case .standard: return ["007AFF", "34C759", "6155F5", "AF52DE"]
        case .tangerine: return ["FF8D28", "FF9500", "34C759", "AF52DE"]
        }
    }
}

// MARK: - 37 个语义色

enum AirSemanticColor: Int, CaseIterable {
    case airAction = 0
    case airActionBlue
    case airActionGreen
    case airActionIndigo
    case airActionOrange
    case airActionPurple
    case airActionRed
    case airLabelDisabled
    case airLabelSecondary
    case airBackground
    case airBackgroundQuaternary
    case airBackgroundSecondary
    case airBackgroundTertiary
    case airBgStop1
    case airBgStop2
    case airPrimaryFill
    case airQuaternaryFill
    case airSecondaryFill
    case airSegmentedSelection
    case airTertiaryFill
    case airForegroundLabel
    case airLabel
    case airLabelQuaternary
    case airLabelTertiary
    case airOverlay
    case airSeparator
    case airSeparatorNonOpaque
    case airStatusError
    case airStatusInfo
    case airStatusSuccess
    case airStatusWarning
    case airContextMenuBackground
    case airAccentBrand
    case airActionBlue20
    case airBackgroundPure
    case airBackgroundSheet
    case airSelectedTabLabel
}

// MARK: - 颜色解析

extension UIColor {
    convenience init(airHex: String, alpha: CGFloat = 1) {
        var cleaned = airHex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        if cleaned.count == 8 {
            var value: UInt64 = 0
            Scanner(string: cleaned).scanHexInt64(&value)
            self.init(red: CGFloat((value >> 24) & 0xFF) / 255,
                      green: CGFloat((value >> 16) & 0xFF) / 255,
                      blue: CGFloat((value >> 8) & 0xFF) / 255,
                      alpha: CGFloat(value & 0xFF) / 255)
        } else {
            var value: UInt64 = 0
            Scanner(string: cleaned).scanHexInt64(&value)
            self.init(red: CGFloat((value >> 16) & 0xFF) / 255,
                      green: CGFloat((value >> 8) & 0xFF) / 255,
                      blue: CGFloat(value & 0xFF) / 255,
                      alpha: alpha)
        }
    }
}

extension Color {
    init(hex: String, alpha: Double = 1) {
        self.init(UIColor(airHex: hex, alpha: alpha))
    }
}

// MARK: - 色板

struct AirColorValue {
    let hex: String
    let alpha: CGFloat

    init(_ hex: String, _ alpha: CGFloat = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    var uiColor: UIColor { UIColor(airHex: hex, alpha: alpha) }
    var color: Color { Color(uiColor: uiColor) }
}

enum AirThemeMetrics {
    static var isModernOS: Bool {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26
    }
}

struct AirPalette {
    let values: [AirSemanticColor: AirColorValue]

    func value(_ semantic: AirSemanticColor) -> AirColorValue {
        values[semantic] ?? AirColorValue("FF0000")
    }

    static func make(theme: AirThemeID, dark: Bool, modern: Bool = AirThemeMetrics.isModernOS) -> AirPalette {
        let brand = theme == .standard
            ? (modern ? (dark ? "0A84FF" : "007AFF") : (dark ? "0091FF" : "0088FF"))
            : (dark ? "FF9230" : "FF8D28")

        var v: [AirSemanticColor: AirColorValue] = [:]
        v[.airAction] = AirColorValue(brand)
        v[.airActionBlue] = AirColorValue(modern ? (dark ? "0A84FF" : "007AFF") : (dark ? "0091FF" : "0088FF"))
        v[.airActionGreen] = AirColorValue(dark ? "30D158" : "34C759")
        v[.airActionIndigo] = AirColorValue(dark ? "6B5DFF" : "6155F5")
        v[.airActionOrange] = AirColorValue(modern ? (dark ? "FF9F0A" : "FF9500") : (dark ? "FF9230" : "FF8D28"))
        v[.airActionPurple] = AirColorValue(modern ? (dark ? "BF5AF2" : "AF52DE") : (dark ? "DB34F2" : "CB30E0"))
        v[.airActionRed] = AirColorValue(modern ? (dark ? "FF453A" : "FF3B30") : (dark ? "FF4245" : "FF383C"))
        v[.airLabelDisabled] = AirColorValue(brand)
        v[.airLabelSecondary] = dark ? AirColorValue("EBEBF5", 0.06) : AirColorValue("3C3C43", 0.18)
        v[.airBackground] = dark ? AirColorValue(brand) : AirColorValue("F2F2F7")
        v[.airBackgroundQuaternary] = dark ? AirColorValue("FFFFFF", 0.18) : AirColorValue("FFFFFF")
        v[.airBackgroundSecondary] = dark ? AirColorValue("FFFFFF", 0.08) : AirColorValue("FFFFFF")
        v[.airBackgroundTertiary] = dark ? AirColorValue("FFFFFF", 0.12) : AirColorValue("F2F2F7")
        if theme == .tangerine {
            v[.airBgStop1] = AirColorValue(dark ? "341F0D" : "FAF0E8")
            v[.airBgStop2] = AirColorValue(dark ? "120802" : "FAF7F5")
        } else {
            v[.airBgStop1] = AirColorValue(dark ? "0D2034" : "FBFAFA")
            v[.airBgStop2] = AirColorValue(dark ? "0D2034" : "EFEFEF")
        }
        v[.airPrimaryFill] = AirColorValue(modern && !dark ? "787880" : "787878")
        v[.airQuaternaryFill] = AirColorValue(modern && !dark ? "787878" : "787878", 0.08)
        v[.airSecondaryFill] = AirColorValue(modern && !dark ? "787880" : "787878", modern && !dark ? 0.08 : 0.16)
        v[.airSegmentedSelection] = AirColorValue(dark ? "6C6C71" : "E5E5EA")
        v[.airTertiaryFill] = AirColorValue(modern && !dark ? "787880" : "767680", 0.12)
        v[.airForegroundLabel] = AirColorValue("FFFFFF")
        v[.airLabel] = AirColorValue("FFFFFF")
        v[.airLabelQuaternary] = dark ? AirColorValue("EBEBF5", 0.06) : AirColorValue("3C3C43", 0.18)
        v[.airLabelTertiary] = dark ? AirColorValue("EBEBF5", 0.06) : AirColorValue("3C3C43", 0.18)
        if modern {
            v[.airOverlay] = dark ? AirColorValue("EBEBF5", 0.06) : AirColorValue("FFFFFF", 0.18)
            v[.airSeparator] = AirColorValue(dark ? "FFFFFF" : "C6C6C8", dark ? 0.06 : 1)
            v[.airSeparatorNonOpaque] = AirColorValue("545456", dark ? 0.06 : 0.3)
            v[.airContextMenuBackground] = AirColorValue("505050", 0.9)
        } else {
            v[.airOverlay] = dark ? AirColorValue("121212", 0.56) : AirColorValue("29293A", 0.23)
            v[.airSeparator] = AirColorValue(dark ? "FFFFFF" : "C6C6C8", dark ? 0.56 : 1)
            v[.airSeparatorNonOpaque] = AirColorValue(dark ? "FFFFFF" : "FFFFFF", dark ? 0.17 : 1)
            v[.airContextMenuBackground] = AirColorValue("F3F3F3", 0.9)
        }
        v[.airStatusError] = AirColorValue(modern ? (dark ? "FF453A" : "FF3B30") : (dark ? "FF4245" : "FF383C"))
        v[.airStatusInfo] = AirColorValue(modern ? (dark ? "0A84FF" : "007AFF") : (dark ? "0091FF" : "0088FF"))
        v[.airStatusSuccess] = AirColorValue(dark ? "30D158" : "34C759")
        v[.airStatusWarning] = AirColorValue(modern ? (dark ? "FFD60A" : "FFCC00") : (dark ? "FFD600" : "FFCC00"))
        v[.airContextMenuBackground] = AirColorValue(modern ? "505050" : "F3F3F3", 0.9)
        v[.airAccentBrand] = AirColorValue(brand)
        v[.airActionBlue20] = AirColorValue(
            modern ? (dark ? "0A84FF" : "007AFF") : (dark ? "0091FF" : "0088FF"), 0.2)
        v[.airBackgroundPure] = AirColorValue(dark ? "1C1C1E" : "FFFFFF")
        v[.airBackgroundSheet] = AirColorValue(dark ? "1C1C1E" : "F2F2F7")
        v[.airSelectedTabLabel] = theme == .standard
            ? AirColorValue(dark && modern ? "FFFFFF" : "0088FF")
            : AirColorValue(brand)
        return AirPalette(values: v)
    }
}

// MARK: - 主题管理

@MainActor
final class ThemeManager: ObservableObject {
    static let themeKey = "appThemeId"
    private static let hasChosenKey = "hasUserChosenTheme"

    @Published var themeID: AirThemeID {
        didSet {
            UserDefaults.standard.set(themeID.rawValue, forKey: Self.themeKey)
            UserDefaults.standard.set(true, forKey: Self.hasChosenKey)
        }
    }

    @Published var isDark: Bool = false

    var palette: AirPalette {
        AirPalette.make(theme: themeID, dark: isDark)
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: Self.themeKey) ?? ""
        themeID = AirThemeID(rawValue: raw) ?? .standard
    }

    func color(_ semantic: AirSemanticColor) -> Color {
        palette.value(semantic).color
    }

    func uiColor(_ semantic: AirSemanticColor) -> UIColor {
        palette.value(semantic).uiColor
    }

    var brand: Color { color(.airAccentBrand) }
    var brandGradient: LinearGradient {
        LinearGradient(colors: [color(.airAction), color(.airAccentBrand).opacity(0.78)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var backgroundGradient: LinearGradient {
        LinearGradient(colors: [color(.airBgStop1), color(.airBgStop2)],
                       startPoint: .top, endPoint: .bottom)
    }

    // 内容层用的派生色（对应原应用 darkTextColor / labelColor 的实际用法）
    var contentLabel: Color { isDark ? Color(hex: "F2F2F7") : Color(hex: "1C1C1E") }
    var contentSecondary: Color { isDark ? Color(hex: "EBEBF5", alpha: 0.6) : Color(hex: "3C3C43", alpha: 0.6) }
    var contentTertiary: Color { isDark ? Color(hex: "EBEBF5", alpha: 0.38) : Color(hex: "3C3C43", alpha: 0.38) }
    var cardBackground: Color { isDark ? Color(hex: "1C1C1E") : Color.white }
    var groupedBackground: Color { isDark ? Color(hex: "000000") : Color(hex: "F2F2F7") }
    var inputFill: Color { isDark ? Color.white.opacity(0.08) : Color(hex: "787880", alpha: 0.08) }
    var separator: Color { color(.airSeparator) }
    var success: Color { color(.airStatusSuccess) }
    var danger: Color { color(.airStatusError) }
    var warning: Color { color(.airStatusWarning) }
    var info: Color { color(.airStatusInfo) }
}

// MARK: - 设计令牌

enum AirSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 26
    static let page: CGFloat = 20
}

enum AirRadius {
    static let card: CGFloat = 20
    static let primary: CGFloat = 26
    static let more: CGFloat = 22
    static let field: CGFloat = 16
    static let chip: CGFloat = 14
}

enum AirFont {
    static let hero = Font.system(size: 30, weight: .semibold)
    static let pageTitle = Font.system(size: 26, weight: .bold)
    static let title = Font.system(size: 20, weight: .bold)
    static let headline = Font.system(size: 17, weight: .semibold)
    static let body = Font.system(size: 17, weight: .regular)
    static let callout = Font.system(size: 15, weight: .regular)
    static let footnote = Font.system(size: 13, weight: .regular)
    static let caption = Font.system(size: 12, weight: .regular)
    static let tiny = Font.system(size: 11, weight: .medium)
    static let button = Font.system(size: 17, weight: .semibold)
}

// MARK: - 基础背景

struct AirBackgroundView: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ZStack {
            theme.backgroundGradient
            RadialGradient(colors: [theme.brand.opacity(theme.isDark ? 0.30 : 0.10), .clear],
                           center: .topTrailing, startRadius: 20, endRadius: 420)
            RadialGradient(colors: [theme.color(.airActionPurple).opacity(theme.isDark ? 0.16 : 0.05), .clear],
                           center: .bottomLeading, startRadius: 10, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

struct AirScreen<Content: View>: View {
    @EnvironmentObject private var theme: ThemeManager
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            AirBackgroundView()
            content()
        }
        .tint(theme.brand)
    }
}

// MARK: - 通用组件

struct AirGlassCard<Content: View>: View {
    @EnvironmentObject private var theme: ThemeManager
    var padding: CGFloat = AirSpacing.md
    var radius: CGFloat = AirRadius.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(theme.isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.72))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(theme.isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.85), lineWidth: 1)
            )
    }
}

struct AirCard<Content: View>: View {
    @EnvironmentObject private var theme: ThemeManager
    var padding: CGFloat = AirSpacing.md
    var radius: CGFloat = AirRadius.card
    var background: Color? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(background ?? theme.cardBackground)
                    .shadow(color: Color.black.opacity(theme.isDark ? 0.25 : 0.05), radius: 18, x: 0, y: 8)
            )
    }
}

struct AirPrimaryButton: View {
    @EnvironmentObject private var theme: ThemeManager
    let title: String
    var systemImage: String? = nil
    var isLoading: Bool = false
    var enabled: Bool = true
    var gradient: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: {
            guard enabled && !isLoading else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        }) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(.white)
                } else if let systemImage {
                    Image(systemName: systemImage).font(.system(size: 17, weight: .semibold))
                }
                Text(title).font(AirFont.button)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                Group {
                    if gradient {
                        theme.brandGradient
                    } else {
                        theme.brand
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: AirRadius.primary, style: .continuous))
            .shadow(color: theme.brand.opacity(enabled ? 0.32 : 0), radius: 16, x: 0, y: 8)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!enabled || isLoading)
    }
}

struct AirSecondaryButton: View {
    @EnvironmentObject private var theme: ThemeManager
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(AirFont.headline)
            .foregroundStyle(theme.contentLabel)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: AirRadius.more, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AirRadius.more, style: .continuous)
                    .strokeBorder(theme.isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct AirIconButton: View {
    @EnvironmentObject private var theme: ThemeManager
    let systemName: String
    var size: CGFloat = 18
    var tint: Color? = nil
    var padding: CGFloat = 10
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(tint ?? theme.contentLabel)
                .frame(width: 40, height: 40)
                .background(
                    Circle().fill(theme.isDark ? Color.white.opacity(0.09) : Color.white.opacity(0.78))
                )
                .overlay(Circle().strokeBorder(theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.04), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(systemName))
    }
}

struct AirChip: View {
    @EnvironmentObject private var theme: ThemeManager
    let text: String
    var icon: String? = nil
    var selected: Bool = false
    var action: (() -> Void)? = nil

    var body: some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
                Text(text).font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(selected ? .white : theme.contentLabel)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(selected ? AnyShapeStyle(theme.brandGradient) : AnyShapeStyle(theme.inputFill))
            )
            .overlay(Capsule().strokeBorder(selected ? Color.clear : theme.separator.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct AirSegmentedControl: View {
    @EnvironmentObject private var theme: ThemeManager
    let items: [String]
    @Binding var selection: Int
    var height: CGFloat = 40

    var body: some View {
        GeometryReader { proxy in
            let count = max(items.count, 1)
            let itemWidth = (proxy.size.width - 4) / CGFloat(count)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                    .fill(theme.inputFill)
                RoundedRectangle(cornerRadius: (height - 6) / 2, style: .continuous)
                    .fill(theme.isDark ? Color.white.opacity(0.16) : Color.white)
                    .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)
                    .frame(width: itemWidth, height: height - 6)
                    .offset(x: 2 + CGFloat(selection) * itemWidth)
                    .animation(.spring(response: 0.34, dampingFraction: 0.82), value: selection)
                HStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { index in
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                selection = index
                            }
                            UISelectionFeedbackGenerator().selectionChanged()
                        } label: {
                            Text(items[index])
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(selection == index ? theme.contentLabel : theme.contentSecondary)
                                .frame(width: itemWidth, height: height)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(height: height)
    }
}

struct AirEmptyState: View {
    @EnvironmentObject private var theme: ThemeManager
    let icon: String
    let title: String
    var message: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(theme.brand.opacity(0.10)).frame(width: 74, height: 74)
                Image(systemName: icon)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(theme.brand)
            }
            Text(title)
                .font(AirFont.headline)
                .foregroundStyle(theme.contentLabel)
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(AirFont.callout)
                    .foregroundStyle(theme.contentSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(theme.brand.opacity(0.12), in: Capsule())
                    .foregroundStyle(theme.brand)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

struct AirSearchBar: View {
    @EnvironmentObject private var theme: ThemeManager
    @Binding var text: String
    var placeholder: String = "搜索"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.contentTertiary)
            TextField(placeholder, text: $text)
                .font(AirFont.body)
                .foregroundStyle(theme.contentLabel)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.contentTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(theme.inputFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct AirNavHeader<Trailing: View>: View {
    @EnvironmentObject private var theme: ThemeManager
    let title: String
    var subtitle: String? = nil
    var showsBack: Bool = false
    var onBack: (() -> Void)? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            if showsBack {
                Button {
                    onBack?()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(AirFont.caption).foregroundStyle(theme.contentSecondary)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, AirSpacing.page)
        .padding(.top, 8)
    }
}

extension AirNavHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, showsBack: Bool = false, onBack: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, showsBack: showsBack, onBack: onBack) { EmptyView() }
    }
}

struct AirRowIcon: View {
    @EnvironmentObject private var theme: ThemeManager
    let systemName: String
    var color: Color? = nil

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color ?? theme.brand)
            .frame(width: 30, height: 30)
            .background((color ?? theme.brand).opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct AirToggleRow: View {
    @EnvironmentObject private var theme: ThemeManager
    let icon: String
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var onChange: ((Bool) -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            AirRowIcon(systemName: icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AirFont.body).foregroundStyle(theme.contentLabel)
                if let subtitle {
                    Text(subtitle).font(AirFont.caption).foregroundStyle(theme.contentSecondary)
                }
            }
            Spacer()
            Toggle("", isOn: Binding(get: { isOn }, set: { newValue in
                isOn = newValue
                onChange?(newValue)
            }))
                .labelsHidden()
                .tint(theme.brand)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

struct AirNavigationRow: View {
    @EnvironmentObject private var theme: ThemeManager
    let icon: String
    let title: String
    var subtitle: String? = nil
    var detail: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AirRowIcon(systemName: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AirFont.body).foregroundStyle(theme.contentLabel)
                    if let subtitle {
                        Text(subtitle).font(AirFont.caption).foregroundStyle(theme.contentSecondary)
                    }
                }
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).font(AirFont.callout).foregroundStyle(theme.contentSecondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.contentTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct AirDivider: View {
    @EnvironmentObject private var theme: ThemeManager
    var inset: CGFloat = 16
    var body: some View {
        Rectangle()
            .fill(theme.separator.opacity(0.6))
            .frame(height: 0.6)
            .padding(.leading, inset)
    }
}

struct AirSectionTitle: View {
    @EnvironmentObject private var theme: ThemeManager
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(theme.contentSecondary)
            .textCase(nil)
    }
}

// MARK: - 顶部提示

struct AirBannerView: View {
    @EnvironmentObject private var theme: ThemeManager
    let title: String
    var message: String? = nil
    var icon: String = "wifi.exclamationmark"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 14, weight: .semibold))
                if let message {
                    Text(message).font(.system(size: 12)).opacity(0.85)
                }
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(theme.brand.opacity(0.95), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: theme.brand.opacity(0.3), radius: 12, y: 6)
    }
}

// MARK: - HUD

struct AirHUDView: View {
    @EnvironmentObject private var theme: ThemeManager
    let message: String
    var icon: String = "exclamationmark.circle.fill"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold))
            Text(message).font(.system(size: 15, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(theme.contentLabel)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.separator.opacity(0.5)))
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        .padding(.horizontal, 24)
    }
}

// MARK: - 语言胶囊

struct LanguagePill: View {
    @EnvironmentObject private var theme: ThemeManager
    let language: AirLanguage
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Text(language.flag).font(.system(size: compact ? 14 : 16))
            Text(language.displayName)
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .lineLimit(1)
        }
    }
}

// MARK: - 轻提示

struct AirToastCenter: ViewModifier {
    @EnvironmentObject private var theme: ThemeManager
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let message {
                AirHUDView(message: message)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                            withAnimation { self.message = nil }
                        }
                    }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: message)
    }
}

extension View {
    func airToast(_ message: Binding<String?>) -> some View {
        modifier(AirToastCenter(message: message))
    }

    func airPageBackground() -> some View {
        background(AirBackgroundView())
    }
}
