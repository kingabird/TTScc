import SwiftUI

private struct ThemePaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.palette(
        theme: .nativeTeal,
        appearanceMode: .system,
        systemColorScheme: .light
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
