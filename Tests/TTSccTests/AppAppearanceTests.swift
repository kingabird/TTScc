import AppKit
import SwiftUI
import XCTest
@testable import TTScc

final class AppAppearanceTests: XCTestCase {
    func testAppearanceModesSetOrClearTheNativeOverride() {
        XCTAssertEqual(AppAppearanceMode.light.appKitAppearance?.name, .aqua)
        XCTAssertEqual(AppAppearanceMode.dark.appKitAppearance?.name, .darkAqua)
        XCTAssertNil(AppAppearanceMode.system.appKitAppearance)
    }

    func testEachThemeUsesReadableTextInBothWindowColorSchemes() {
        for theme in AppTheme.allCases {
            let light = ThemePalette.palette(theme: theme, colorScheme: .light)
            let dark = ThemePalette.palette(theme: theme, colorScheme: .dark)

            XCTAssertGreaterThan(luminance(light.windowBackground), luminance(dark.windowBackground), theme.title)
            XCTAssertGreaterThan(luminance(light.surfaceRaised), luminance(dark.surfaceRaised), theme.title)

            for (scheme, palette) in [("light", light), ("dark", dark)] {
                for foreground in [palette.textPrimary, palette.textSecondary] {
                    for background in [palette.windowBackground, palette.surfaceRaised] {
                        XCTAssertGreaterThanOrEqual(contrast(foreground, background), 4.5, "\(theme.title) (\(scheme))")
                    }
                }
            }
        }
    }

    private func contrast(_ foreground: Color, _ background: Color) -> Float {
        let foregroundLuminance = luminance(foreground)
        let backgroundLuminance = luminance(background)
        return (max(foregroundLuminance, backgroundLuminance) + 0.05)
            / (min(foregroundLuminance, backgroundLuminance) + 0.05)
    }

    private func luminance(_ color: Color) -> Float {
        let resolved = color.resolve(in: EnvironmentValues())
        return 0.2126 * resolved.linearRed + 0.7152 * resolved.linearGreen + 0.0722 * resolved.linearBlue
    }
}
