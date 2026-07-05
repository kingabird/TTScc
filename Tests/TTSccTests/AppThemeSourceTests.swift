import XCTest

final class AppThemeSourceTests: XCTestCase {
    func testThemeModelDefinesThreeThemesAndThreeAppearanceModes() throws {
        let source = try sourceFile("Sources/TTScc/Models/AppTheme.swift")

        XCTAssertTrue(source.contains("enum AppTheme: String, CaseIterable, Codable"))
        XCTAssertTrue(source.contains("case nativeTeal"))
        XCTAssertTrue(source.contains("case warmPaper"))
        XCTAssertTrue(source.contains("case studioContrast"))
        XCTAssertTrue(source.contains("enum AppAppearanceMode: String, CaseIterable, Codable"))
        XCTAssertTrue(source.contains("case system"))
        XCTAssertTrue(source.contains("case light"))
        XCTAssertTrue(source.contains("case dark"))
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
