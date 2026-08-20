import SwiftUI

public enum AppTheme: String, CaseIterable, Codable, Identifiable {
    case nativeTeal
    case warmPaper
    case pixelmatorPink
    case studioContrast

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .nativeTeal: "原生青绿"
        case .warmPaper: "暖纸面"
        case .pixelmatorPink: "莓粉 Pro"
        case .studioContrast: "暗色 Studio"
        }
    }

    public var subtitle: String {
        switch self {
        case .nativeTeal: "保留 macOS 原生感，用青绿统一音频强调。"
        case .warmPaper: "偏阅读和长文本编辑的低压暖色界面。"
        case .pixelmatorPink: "参考 Pixelmator Pro 的深色工作台和亮粉强调。"
        case .studioContrast: "更接近音频控制台，突出波形和状态。"
        }
    }
}

public enum AppAppearanceMode: String, CaseIterable, Codable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    public func resolved(systemColorScheme: ColorScheme) -> ResolvedAppearance {
        switch self {
        case .system:
            systemColorScheme == .dark ? .dark : .light
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

public enum ResolvedAppearance {
    case light
    case dark
}

public struct ThemePalette {
    public var windowBackground: Color
    public var sidebarBackground: Color
    public var surface: Color
    public var surfaceMuted: Color
    public var surfaceRaised: Color
    public var border: Color
    public var borderStrong: Color
    public var accent: Color
    public var accentSoft: Color
    public var textPrimary: Color
    public var textSecondary: Color
    public var waveformBase: Color
    public var waveformPlayed: Color
    public var statusSuccess: Color
    public var statusWarning: Color
    public var statusError: Color

    public static func palette(
        theme: AppTheme,
        appearanceMode: AppAppearanceMode,
        systemColorScheme: ColorScheme
    ) -> ThemePalette {
        let appearance = appearanceMode.resolved(systemColorScheme: systemColorScheme)
        switch (theme, appearance) {
        case (.nativeTeal, .light):
            return .nativeTealLight
        case (.nativeTeal, .dark):
            return .nativeTealDark
        case (.warmPaper, .light):
            return .warmPaperLight
        case (.warmPaper, .dark):
            return .warmPaperDark
        case (.pixelmatorPink, .light):
            return .pixelmatorPinkLight
        case (.pixelmatorPink, .dark):
            return .pixelmatorPinkDark
        case (.studioContrast, .light):
            return .studioContrastLight
        case (.studioContrast, .dark):
            return .studioContrastDark
        }
    }
}

private extension ThemePalette {
    static let nativeTealLight = ThemePalette(
        windowBackground: Color(red: 0.96, green: 0.97, blue: 0.97),
        sidebarBackground: Color(red: 0.92, green: 0.94, blue: 0.95),
        surface: Color(red: 1.00, green: 1.00, blue: 1.00),
        surfaceMuted: Color(red: 0.94, green: 0.96, blue: 0.96),
        surfaceRaised: Color(red: 0.98, green: 0.99, blue: 0.99),
        border: Color(red: 0.78, green: 0.82, blue: 0.84).opacity(0.70),
        borderStrong: Color(red: 0.35, green: 0.43, blue: 0.46).opacity(0.42),
        accent: Color(red: 0.06, green: 0.56, blue: 0.52),
        accentSoft: Color(red: 0.06, green: 0.56, blue: 0.52).opacity(0.12),
        textPrimary: Color(red: 0.12, green: 0.14, blue: 0.16),
        textSecondary: Color(red: 0.39, green: 0.44, blue: 0.48),
        waveformBase: Color(red: 0.32, green: 0.70, blue: 0.66).opacity(0.38),
        waveformPlayed: Color(red: 0.06, green: 0.56, blue: 0.52),
        statusSuccess: Color(red: 0.15, green: 0.55, blue: 0.30),
        statusWarning: Color(red: 0.75, green: 0.44, blue: 0.08),
        statusError: Color(red: 0.78, green: 0.18, blue: 0.16)
    )

    static let nativeTealDark = ThemePalette(
        windowBackground: Color(red: 0.10, green: 0.12, blue: 0.13),
        sidebarBackground: Color(red: 0.13, green: 0.16, blue: 0.17),
        surface: Color(red: 0.16, green: 0.19, blue: 0.20),
        surfaceMuted: Color(red: 0.12, green: 0.15, blue: 0.16),
        surfaceRaised: Color(red: 0.19, green: 0.22, blue: 0.23),
        border: Color.white.opacity(0.12),
        borderStrong: Color.white.opacity(0.24),
        accent: Color(red: 0.30, green: 0.82, blue: 0.75),
        accentSoft: Color(red: 0.30, green: 0.82, blue: 0.75).opacity(0.16),
        textPrimary: Color(red: 0.91, green: 0.94, blue: 0.95),
        textSecondary: Color(red: 0.66, green: 0.72, blue: 0.74),
        waveformBase: Color(red: 0.30, green: 0.82, blue: 0.75).opacity(0.32),
        waveformPlayed: Color(red: 0.30, green: 0.82, blue: 0.75),
        statusSuccess: Color(red: 0.45, green: 0.84, blue: 0.55),
        statusWarning: Color(red: 0.92, green: 0.62, blue: 0.24),
        statusError: Color(red: 0.95, green: 0.36, blue: 0.32)
    )

    static let warmPaperLight = ThemePalette(
        windowBackground: Color(red: 0.97, green: 0.95, blue: 0.92),
        sidebarBackground: Color(red: 0.93, green: 0.90, blue: 0.86),
        surface: Color(red: 1.00, green: 0.98, blue: 0.94),
        surfaceMuted: Color(red: 0.95, green: 0.91, blue: 0.85),
        surfaceRaised: Color(red: 1.00, green: 0.99, blue: 0.96),
        border: Color(red: 0.74, green: 0.65, blue: 0.54).opacity(0.52),
        borderStrong: Color(red: 0.45, green: 0.35, blue: 0.25).opacity(0.38),
        accent: Color(red: 0.72, green: 0.43, blue: 0.09),
        accentSoft: Color(red: 0.72, green: 0.43, blue: 0.09).opacity(0.13),
        textPrimary: Color(red: 0.16, green: 0.15, blue: 0.13),
        textSecondary: Color(red: 0.46, green: 0.40, blue: 0.33),
        waveformBase: Color(red: 0.82, green: 0.56, blue: 0.24).opacity(0.40),
        waveformPlayed: Color(red: 0.72, green: 0.43, blue: 0.09),
        statusSuccess: Color(red: 0.27, green: 0.55, blue: 0.28),
        statusWarning: Color(red: 0.75, green: 0.44, blue: 0.08),
        statusError: Color(red: 0.72, green: 0.20, blue: 0.16)
    )

    static let warmPaperDark = ThemePalette(
        windowBackground: Color(red: 0.16, green: 0.14, blue: 0.12),
        sidebarBackground: Color(red: 0.20, green: 0.17, blue: 0.14),
        surface: Color(red: 0.24, green: 0.20, blue: 0.16),
        surfaceMuted: Color(red: 0.18, green: 0.16, blue: 0.13),
        surfaceRaised: Color(red: 0.29, green: 0.24, blue: 0.19),
        border: Color(red: 0.86, green: 0.73, blue: 0.55).opacity(0.16),
        borderStrong: Color(red: 0.86, green: 0.73, blue: 0.55).opacity(0.30),
        accent: Color(red: 0.91, green: 0.63, blue: 0.28),
        accentSoft: Color(red: 0.91, green: 0.63, blue: 0.28).opacity(0.16),
        textPrimary: Color(red: 0.94, green: 0.89, blue: 0.82),
        textSecondary: Color(red: 0.74, green: 0.67, blue: 0.58),
        waveformBase: Color(red: 0.91, green: 0.63, blue: 0.28).opacity(0.28),
        waveformPlayed: Color(red: 0.91, green: 0.63, blue: 0.28),
        statusSuccess: Color(red: 0.58, green: 0.80, blue: 0.45),
        statusWarning: Color(red: 0.95, green: 0.66, blue: 0.24),
        statusError: Color(red: 0.94, green: 0.38, blue: 0.32)
    )

    static let pixelmatorPinkLight = ThemePalette(
        windowBackground: Color(red: 0.95, green: 0.95, blue: 0.95),
        sidebarBackground: Color(red: 0.97, green: 0.97, blue: 0.97),
        surface: Color(red: 1.00, green: 1.00, blue: 1.00),
        surfaceMuted: Color(red: 0.91, green: 0.91, blue: 0.91),
        surfaceRaised: Color(red: 0.86, green: 0.73, blue: 0.68),
        border: Color(red: 0.82, green: 0.82, blue: 0.82).opacity(0.74),
        borderStrong: Color(red: 0.58, green: 0.58, blue: 0.58).opacity(0.46),
        accent: Color(red: 1.00, green: 0.20, blue: 0.29),
        accentSoft: Color(red: 1.00, green: 0.20, blue: 0.29).opacity(0.14),
        textPrimary: Color(red: 0.16, green: 0.16, blue: 0.16),
        textSecondary: Color(red: 0.42, green: 0.42, blue: 0.42),
        waveformBase: Color(red: 0.85, green: 0.58, blue: 0.58).opacity(0.42),
        waveformPlayed: Color(red: 1.00, green: 0.20, blue: 0.29),
        statusSuccess: Color(red: 0.24, green: 0.58, blue: 0.34),
        statusWarning: Color(red: 0.72, green: 0.47, blue: 0.12),
        statusError: Color(red: 1.00, green: 0.20, blue: 0.29)
    )

    static let pixelmatorPinkDark = ThemePalette(
        windowBackground: Color(red: 0.10, green: 0.10, blue: 0.10),
        sidebarBackground: Color(red: 0.12, green: 0.12, blue: 0.12),
        surface: Color(red: 0.17, green: 0.17, blue: 0.18),
        surfaceMuted: Color(red: 0.21, green: 0.21, blue: 0.22),
        surfaceRaised: Color(red: 0.24, green: 0.24, blue: 0.25),
        border: Color.white.opacity(0.12),
        borderStrong: Color(red: 0.85, green: 0.58, blue: 0.58).opacity(0.34),
        accent: Color(red: 1.00, green: 0.20, blue: 0.29),
        accentSoft: Color(red: 1.00, green: 0.20, blue: 0.29).opacity(0.18),
        textPrimary: Color(red: 0.94, green: 0.94, blue: 0.94),
        textSecondary: Color(red: 0.68, green: 0.67, blue: 0.67),
        waveformBase: Color(red: 0.85, green: 0.58, blue: 0.58).opacity(0.32),
        waveformPlayed: Color(red: 1.00, green: 0.20, blue: 0.29),
        statusSuccess: Color(red: 0.47, green: 0.84, blue: 0.55),
        statusWarning: Color(red: 0.94, green: 0.65, blue: 0.28),
        statusError: Color(red: 1.00, green: 0.20, blue: 0.29)
    )

    static let studioContrastLight = ThemePalette(
        windowBackground: Color(red: 0.92, green: 0.94, blue: 0.95),
        sidebarBackground: Color(red: 0.86, green: 0.89, blue: 0.91),
        surface: Color(red: 0.99, green: 1.00, blue: 1.00),
        surfaceMuted: Color(red: 0.89, green: 0.92, blue: 0.94),
        surfaceRaised: Color(red: 1.00, green: 1.00, blue: 1.00),
        border: Color(red: 0.52, green: 0.58, blue: 0.62).opacity(0.36),
        borderStrong: Color(red: 0.22, green: 0.28, blue: 0.32).opacity(0.42),
        accent: Color(red: 0.12, green: 0.58, blue: 0.45),
        accentSoft: Color(red: 0.12, green: 0.58, blue: 0.45).opacity(0.13),
        textPrimary: Color(red: 0.08, green: 0.10, blue: 0.12),
        textSecondary: Color(red: 0.34, green: 0.39, blue: 0.42),
        waveformBase: Color(red: 0.16, green: 0.67, blue: 0.52).opacity(0.34),
        waveformPlayed: Color(red: 0.12, green: 0.58, blue: 0.45),
        statusSuccess: Color(red: 0.18, green: 0.55, blue: 0.30),
        statusWarning: Color(red: 0.72, green: 0.48, blue: 0.10),
        statusError: Color(red: 0.74, green: 0.19, blue: 0.17)
    )

    static let studioContrastDark = ThemePalette(
        windowBackground: Color(red: 0.08, green: 0.10, blue: 0.12),
        sidebarBackground: Color(red: 0.11, green: 0.14, blue: 0.16),
        surface: Color(red: 0.15, green: 0.18, blue: 0.20),
        surfaceMuted: Color(red: 0.12, green: 0.15, blue: 0.17),
        surfaceRaised: Color(red: 0.18, green: 0.22, blue: 0.24),
        border: Color.white.opacity(0.12),
        borderStrong: Color.white.opacity(0.26),
        accent: Color(red: 0.33, green: 0.82, blue: 0.65),
        accentSoft: Color(red: 0.33, green: 0.82, blue: 0.65).opacity(0.16),
        textPrimary: Color(red: 0.93, green: 0.95, blue: 0.96),
        textSecondary: Color(red: 0.66, green: 0.71, blue: 0.74),
        waveformBase: Color(red: 0.33, green: 0.82, blue: 0.65).opacity(0.30),
        waveformPlayed: Color(red: 0.33, green: 0.82, blue: 0.65),
        statusSuccess: Color(red: 0.46, green: 0.84, blue: 0.55),
        statusWarning: Color(red: 0.94, green: 0.64, blue: 0.24),
        statusError: Color(red: 0.96, green: 0.36, blue: 0.32)
    )
}
