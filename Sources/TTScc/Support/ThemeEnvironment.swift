import AppKit
import SwiftUI

extension AppAppearanceMode {
    var appKitAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

struct AppThemeModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let theme: AppTheme
    let appearanceMode: AppAppearanceMode
    let setTheme: (AppTheme) -> Void
    let setAppearanceMode: (AppAppearanceMode) -> Void

    func body(content: Content) -> some View {
        let palette = ThemePalette.palette(theme: theme, colorScheme: colorScheme)
        content
            .environment(\.themePalette, palette)
            .environment(\.appTheme, theme)
            .environment(\.appAppearanceMode, appearanceMode)
            .environment(\.setAppTheme, setTheme)
            .environment(\.setAppAppearanceMode, setAppearanceMode)
            .tint(palette.accent)
    }
}

private struct ThemePaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.palette(
        theme: .nativeTeal,
        colorScheme: .light
    )
}

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = .nativeTeal
}

private struct AppAppearanceModeKey: EnvironmentKey {
    static let defaultValue: AppAppearanceMode = .system
}

private struct SetAppThemeKey: EnvironmentKey {
    static let defaultValue: (AppTheme) -> Void = { _ in }
}

private struct SetAppAppearanceModeKey: EnvironmentKey {
    static let defaultValue: (AppAppearanceMode) -> Void = { _ in }
}

extension EnvironmentValues {
    var themePalette: ThemePalette {
        get { self[ThemePaletteKey.self] }
        set { self[ThemePaletteKey.self] = newValue }
    }

    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }

    var appAppearanceMode: AppAppearanceMode {
        get { self[AppAppearanceModeKey.self] }
        set { self[AppAppearanceModeKey.self] = newValue }
    }

    var setAppTheme: (AppTheme) -> Void {
        get { self[SetAppThemeKey.self] }
        set { self[SetAppThemeKey.self] = newValue }
    }

    var setAppAppearanceMode: (AppAppearanceMode) -> Void {
        get { self[SetAppAppearanceModeKey.self] }
        set { self[SetAppAppearanceModeKey.self] = newValue }
    }
}
