import XCTest

final class AppThemeSourceTests: XCTestCase {
    func testThemeModelDefinesThemesAndAppearanceModes() throws {
        let source = try sourceFile("Sources/TTScc/Models/AppTheme.swift")

        XCTAssertTrue(source.contains("enum AppTheme: String, CaseIterable, Codable"))
        XCTAssertTrue(source.contains("case nativeTeal"))
        XCTAssertTrue(source.contains("case warmPaper"))
        XCTAssertTrue(source.contains("case pixelmatorPink"))
        XCTAssertTrue(source.contains("case studioContrast"))
        XCTAssertTrue(source.contains("enum AppAppearanceMode: String, CaseIterable, Codable"))
        XCTAssertTrue(source.contains("case system"))
        XCTAssertTrue(source.contains("case light"))
        XCTAssertTrue(source.contains("case dark"))
    }

    func testPixelmatorPinkThemeDefinesLightAndDarkPalettes() throws {
        let source = try sourceFile("Sources/TTScc/Models/AppTheme.swift")

        XCTAssertTrue(source.contains("莓粉 Pro"))
        XCTAssertTrue(source.contains("case (.pixelmatorPink, .light):"))
        XCTAssertTrue(source.contains("case (.pixelmatorPink, .dark):"))
        XCTAssertTrue(source.contains("static let pixelmatorPinkLight = ThemePalette("))
        XCTAssertTrue(source.contains("static let pixelmatorPinkDark = ThemePalette("))
        XCTAssertTrue(
            source.contains("Color(red: 1.00, green: 0.20, blue: 0.29)"),
            "The pink theme accent should use the Pixelmator toolbar accent from the provided screenshot."
        )
        XCTAssertTrue(
            source.contains("windowBackground: Color(red: 0.95, green: 0.95, blue: 0.95)"),
            "The Pixelmator pink light palette should use the screenshot's light gray workspace background."
        )
        XCTAssertTrue(
            source.contains("sidebarBackground: Color(red: 0.97, green: 0.97, blue: 0.97)"),
            "The Pixelmator pink light palette should use the screenshot's near-white side panels."
        )
        XCTAssertTrue(
            source.contains("waveformBase: Color(red: 0.85, green: 0.58, blue: 0.58).opacity(0.42)"),
            "The Pixelmator pink light palette should keep the soft pink shape color from the screenshot as the secondary audio color."
        )
        XCTAssertTrue(
            source.contains("surfaceRaised: Color(red: 0.86, green: 0.73, blue: 0.68)"),
            "The Pixelmator pink light palette should retain the warm document color as a raised preview surface."
        )
    }

    func testThemePaletteExposesSemanticTokens() throws {
        let source = try sourceFile("Sources/TTScc/Models/AppTheme.swift")

        for token in [
            "windowBackground", "sidebarBackground", "surface", "surfaceMuted",
            "surfaceRaised", "border", "borderStrong", "accent", "accentSoft",
            "textPrimary", "textSecondary", "waveformBase", "waveformPlayed",
            "statusSuccess", "statusWarning", "statusError"
        ] {
            XCTAssertTrue(source.contains("var \(token): Color"), "Missing token: \(token)")
        }
    }

    func testThemeEnvironmentExposesPaletteAndSelectionActions() throws {
        let source = try sourceFile("Sources/TTScc/Support/ThemeEnvironment.swift")

        XCTAssertTrue(source.contains("@Environment(\\.colorScheme) private var colorScheme"))
        XCTAssertTrue(source.contains("ThemePalette.palette(theme: theme, colorScheme: colorScheme)"))
        XCTAssertTrue(source.contains(".environment(\\.themePalette, palette)"))
        XCTAssertTrue(source.contains(".tint(palette.accent)"))
        XCTAssertTrue(source.contains("var themePalette: ThemePalette"))
        XCTAssertTrue(source.contains("var appTheme: AppTheme"))
        XCTAssertTrue(source.contains("var appAppearanceMode: AppAppearanceMode"))
        XCTAssertTrue(source.contains("var setAppTheme: (AppTheme) -> Void"))
        XCTAssertTrue(source.contains("var setAppAppearanceMode: (AppAppearanceMode) -> Void"))
    }

    private func sourceFile(_ path: String) throws -> String {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: packageRoot.appending(path: path), encoding: .utf8)
    }
}
