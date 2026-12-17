// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit

enum RTSemanticColor: Int, CaseIterable, Sendable {
    case rtAction = 0
    case rtActionBlue
    case rtActionGreen
    case rtActionIndigo
    case rtActionOrange
    case rtActionPurple
    case rtActionRed
    case rtLabelDisabled
    case rtLabelSecondary
    case rtBackground
    case rtBackgroundQuaternary
    case rtBackgroundSecondary
    case rtBackgroundTertiary
    case rtBgStop1
    case rtBgStop2
    case rtPrimaryFill
    case rtQuaternaryFill
    case rtSecondaryFill
    case rtSegmentedSelection
    case rtTertiaryFill
    case rtForegroundLabel
    case rtLabel
    case rtLabelQuaternary
    case rtLabelTertiary
    case rtOverlay
    case rtSeparator
    case rtSeparatorNonOpaque
    case rtStatusError
    case rtStatusInfo
    case rtStatusSuccess
    case rtStatusWarning
    case rtContextMenuBackground
    case rtAccentBrand
    case rtActionBlue20
    case rtBackgroundPure
    case rtBackgroundSheet
    case rtSelectedTabLabel
}

struct RTColorValue: Sendable {
    let rtHex: String
    let rtAlpha: Double

    init(_ rtHex: String, _ rtAlpha: Double = 1) {
        self.rtHex = rtHex
        self.rtAlpha = rtAlpha
    }
}

enum RTThemePalette {
    /// (theme, mode, OS) 三元组查表。目标最低 iOS 16，使用旧 OS 品牌蓝；iOS 26+ 使用新 OS 取值。
    static func rtValue(_ rtToken: RTSemanticColor, rtTheme: RTThemeID, rtDark: Bool, rtNewOS: Bool) -> RTColorValue {
        let rtBase = rtDefaultValues(rtDark: rtDark, rtNewOS: rtNewOS)
        guard rtTheme == .rtTangerine else { return rtBase[rtToken.rawValue] }
        switch rtToken {
        case .rtAction, .rtLabelDisabled, .rtAccentBrand, .rtSelectedTabLabel:
            return rtDark ? RTColorValue("#FF9230") : RTColorValue("#FF8D28")
        case .rtActionBlue:
            return rtDark ? RTColorValue("#0091FF") : RTColorValue("#0088FF")
        case .rtActionIndigo:
            return rtDark ? RTColorValue("#5E5CE6") : RTColorValue("#5856D6")
        case .rtBackground:
            return rtDark ? RTColorValue("#FF9230") : RTColorValue("#FAF0E8")
        case .rtBgStop1:
            return rtDark ? RTColorValue("#341F0D") : RTColorValue("#FAF0E8")
        case .rtBgStop2:
            return rtDark ? RTColorValue("#120802") : RTColorValue("#FAF7F5")
        default:
            return rtBase[rtToken.rawValue]
        }
    }

    static func rtDefaultValues(rtDark: Bool, rtNewOS: Bool) -> [RTColorValue] {
        if rtDark {
            if rtNewOS {
                return [
                    .init("#0A84FF"), .init("#007AFF"), .init("#30D158"), .init("#6B5DFF"),
                    .init("#FF9F0A"), .init("#BF5AF2"), .init("#FF453A"), .init("#0A84FF"),
                    .init("#EBEBF5", 0.06), .init("#0A84FF"), .init("#FFFFFF", 0.18),
                    .init("#FFFFFF", 0.08), .init("#FFFFFF", 0.12), .init("#0D2034"),
                    .init("#0D2034"), .init("#FFFFFF", 0.28), .init("#FFFFFF", 0.06),
                    .init("#FFFFFF", 0.06), .init("#6C6C71"), .init("#FFFFFF"),
                    .init("#FFFFFF"), .init("#FFFFFF"), .init("#EBEBF5", 0.06),
                    .init("#EBEBF5", 0.06), .init("#EBEBF5", 0.06), .init("#FFFFFF", 0.06),
                    .init("#545456", 0.06), .init("#FF453A"), .init("#0A84FF"),
                    .init("#30D158"), .init("#FFD60A"), .init("#505050", 0.9),
                    .init("#0A84FF"), .init("#0A84FF", 0.2), .init("#1C1C1E"),
                    .init("#1C1C1E"), .init("#FFFFFF")
                ]
            }
            return [
                .init("#0091FF"), .init("#0091FF"), .init("#30D158"), .init("#6B5DFF"),
                .init("#FF9230"), .init("#DB34F2"), .init("#FF4245"), .init("#0091FF"),
                .init("#EBEBF5", 0.06), .init("#0091FF"), .init("#FFFFFF", 0.18),
                .init("#FFFFFF", 0.08), .init("#FFFFFF", 0.12), .init("#0D2034"),
                .init("#0D2034"), .init("#FFFFFF", 0.28), .init("#FFFFFF", 0.06),
                .init("#FFFFFF", 0.06), .init("#6C6C71"), .init("#FFFFFF"),
                .init("#FFFFFF"), .init("#FFFFFF"), .init("#EBEBF5", 0.06),
                .init("#EBEBF5", 0.06), .init("#121212", 0.56), .init("#FFFFFF", 0.56),
                .init("#FFFFFF", 0.17), .init("#FF4245"), .init("#0091FF"),
                .init("#30D158"), .init("#FFD600"), .init("#F3F3F3", 0.9),
                .init("#0091FF"), .init("#0091FF", 0.2), .init("#1C1C1E"),
                .init("#1C1C1E"), .init("#0088FF")
            ]
        }
        if rtNewOS {
            return [
                .init("#007AFF"), .init("#007AFF"), .init("#34C759"), .init("#6155F5"),
                .init("#FF9500"), .init("#AF52DE"), .init("#FF3B30"), .init("#007AFF"),
                .init("#3C3C43", 0.18), .init("#F2F2F7"), .init("#FFFFFF"),
                .init("#FFFFFF"), .init("#F2F2F7"), .init("#FBFAFA"), .init("#EFEFEF"),
                .init("#787880"), .init("#787878", 0.08), .init("#787880", 0.08),
                .init("#E5E5EA"), .init("#787880", 0.12), .init("#FFFFFF"),
                .init("#FFFFFF"), .init("#3C3C43", 0.18), .init("#3C3C43", 0.18),
                .init("#FFFFFF", 0.18), .init("#C6C6C8"), .init("#545456", 0.3),
                .init("#FF3B30"), .init("#007AFF"), .init("#34C759"),
                .init("#FFCC00"), .init("#505050", 0.9), .init("#007AFF"),
                .init("#007AFF", 0.2), .init("#FFFFFF"), .init("#F2F2F7"),
                .init("#007AFF")
            ]
        }
        return [
            .init("#0088FF"), .init("#0088FF"), .init("#34C759"), .init("#6155F5"),
            .init("#FF8D28"), .init("#CB30E0"), .init("#FF383C"), .init("#0088FF"),
            .init("#3C3C43", 0.18), .init("#F2F2F7"), .init("#FFFFFF"),
            .init("#FFFFFF"), .init("#F2F2F7"), .init("#FBFAFA"), .init("#EFEFEF"),
            .init("#787878"), .init("#787878", 0.08), .init("#787878", 0.16),
            .init("#E5E5EA"), .init("#767680", 0.12), .init("#FFFFFF"),
            .init("#FFFFFF"), .init("#3C3C43", 0.18), .init("#3C3C43", 0.18),
            .init("#29293A", 0.23), .init("#C6C6C8"), .init("#FFFFFF"),
            .init("#FF383C"), .init("#0088FF"), .init("#34C759"),
            .init("#FFCC00"), .init("#F3F3F3", 0.9), .init("#0088FF"),
            .init("#0088FF", 0.2), .init("#FFFFFF"), .init("#F2F2F7"),
            .init("#0088FF")
        ]
    }
}

struct RTTheme {
    let rtThemeID: RTThemeID
    let rtColorScheme: ColorScheme

    init(rtThemeID: RTThemeID, rtColorScheme: ColorScheme) {
        self.rtThemeID = rtThemeID
        self.rtColorScheme = rtColorScheme
    }

    var rtIsDark: Bool { rtColorScheme == .dark }
    var rtNewOS: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    func rtColor(_ rtToken: RTSemanticColor, rtAlpha: Double? = nil) -> Color {
        let rtValue = RTThemePalette.rtValue(rtToken, rtTheme: rtThemeID, rtDark: rtIsDark, rtNewOS: rtNewOS)
        return Color.rtHex(rtValue.rtHex, rtAlpha: rtAlpha ?? rtValue.rtAlpha)
    }

    func rtUIColor(_ rtToken: RTSemanticColor, rtAlpha: Double? = nil) -> UIColor {
        let rtValue = RTThemePalette.rtValue(rtToken, rtTheme: rtThemeID, rtDark: rtIsDark, rtNewOS: rtNewOS)
        return UIColor.rtHex(rtValue.rtHex, rtAlpha: rtAlpha ?? rtValue.rtAlpha)
    }

    var rtBackgroundGradient: LinearGradient {
        LinearGradient(
            colors: [rtColor(.rtBgStop1), rtColor(.rtBgStop2)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var rtCard: Color { rtColor(.rtBackgroundSecondary) }
    var rtPrimaryText: Color { rtIsDark ? rtColor(.rtLabel) : Color.rtHex("#1C1C1E") }
    var rtSecondaryText: Color { rtIsDark ? rtColor(.rtLabelSecondary) : Color.rtHex("#3C3C43", rtAlpha: 0.6) }
    var rtSeparator: Color { rtColor(.rtSeparator, rtAlpha: rtIsDark ? 0.3 : 0.7) }
}

extension Color {
    static func rtHex(_ rtHex: String, rtAlpha: Double = 1) -> Color {
        Color(uiColor: UIColor.rtHex(rtHex, rtAlpha: rtAlpha))
    }

    static func rtDynamic(rtLight: Color, rtDark: Color) -> Color {
        Color(uiColor: UIColor { rtTraits in
            rtTraits.userInterfaceStyle == .dark ? UIColor(rtDark) : UIColor(rtLight)
        })
    }
}

extension UIColor {
    static func rtHex(_ rtHex: String, rtAlpha: Double = 1) -> UIColor {
        let rtCleaned = rtHex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        var rtValue: UInt64 = 0
        guard Scanner(string: rtCleaned).scanHexInt64(&rtValue) else { return .clear }
        let rtRed: Double
        let rtGreen: Double
        let rtBlue: Double
        let rtParsedAlpha: Double
        if rtCleaned.count == 8 {
            rtRed = Double((rtValue >> 24) & 0xFF) / 255
            rtGreen = Double((rtValue >> 16) & 0xFF) / 255
            rtBlue = Double((rtValue >> 8) & 0xFF) / 255
            rtParsedAlpha = Double(rtValue & 0xFF) / 255
        } else {
            rtRed = Double((rtValue >> 16) & 0xFF) / 255
            rtGreen = Double((rtValue >> 8) & 0xFF) / 255
            rtBlue = Double(rtValue & 0xFF) / 255
            rtParsedAlpha = 1
        }
        return UIColor(red: rtRed, green: rtGreen, blue: rtBlue, alpha: rtAlpha * rtParsedAlpha)
    }
}

struct RTThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue = RTTheme(rtThemeID: .rtDefault, rtColorScheme: .light)
}

extension EnvironmentValues {
    var rtTheme: RTTheme {
        get { self[RTThemeEnvironmentKey.self] }
        set { self[RTThemeEnvironmentKey.self] = newValue }
    }
}

enum RTDesign {
    static let rtRadiusLarge: CGFloat = 26
    static let rtRadiusCard: CGFloat = 20
    static let rtRadiusSmall: CGFloat = 14
    static let rtSpacing: CGFloat = 16
    static let rtMinHeight: CGFloat = 56
}

struct RTPrimaryButtonStyle: ButtonStyle {
    @Environment(\.rtTheme) private var rtTheme
    var rtEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: RTDesign.rtMinHeight)
            .background(
                RoundedRectangle(cornerRadius: RTDesign.rtRadiusLarge, style: .continuous)
                    .fill(rtTheme.rtColor(.rtAction).opacity(configuration.isPressed ? 0.78 : (rtEnabled ? 1 : 0.4)))
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct RTGlassCard: ViewModifier {
    @Environment(\.rtTheme) private var rtTheme
    var rtPadding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(rtPadding)
            .background(
                RoundedRectangle(cornerRadius: RTDesign.rtRadiusCard, style: .continuous)
                    .fill(rtTheme.rtCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: RTDesign.rtRadiusCard, style: .continuous)
                            .strokeBorder(rtTheme.rtSeparator.opacity(0.5), lineWidth: 0.5)
                    )
            )
    }
}

extension View {
    func rtGlassCard(rtPadding: CGFloat = 16) -> some View {
        modifier(RTGlassCard(rtPadding: rtPadding))
    }

    func rtHideSystemNavigation() -> some View {
        toolbar(.hidden, for: .navigationBar)
    }
}
