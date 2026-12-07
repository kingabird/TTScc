import SwiftUI

struct AppearanceSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.themePalette) private var palette
    @Environment(\.appTheme) private var appTheme
    @Environment(\.appAppearanceMode) private var appAppearanceMode
    @Environment(\.setAppTheme) private var setAppTheme
    @Environment(\.setAppAppearanceMode) private var setAppAppearanceMode

    private let columns = [
        GridItem(.adaptive(minimum: 180), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                themeSection
                modeSection
                resetButton
                Spacer(minLength: 0)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.windowBackground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("外观")
                .font(.title2.weight(.semibold))
                .foregroundStyle(palette.textPrimary)
            Text("选择 TTScc 的配色主题和明暗模式。设置会立即生效。")
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("主题")
                .font(.headline)
                .foregroundStyle(palette.textPrimary)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(AppTheme.allCases) { theme in
                    ThemePreviewCard(
                        theme: theme,
                        previewPalette: ThemePalette.palette(
                            theme: theme,
                            colorScheme: colorScheme
                        ),
                        isSelected: theme == appTheme
                    ) {
                        setAppTheme(theme)
                    }
                }
            }
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("模式")
                .font(.headline)
                .foregroundStyle(palette.textPrimary)

            Picker("模式", selection: appearanceModeBinding) {
                ForEach(AppAppearanceMode.allCases) { mode in
                    Text(mode.title)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 360)
        }
    }

    private var resetButton: some View {
        Button {
            setAppTheme(.nativeTeal)
            setAppAppearanceMode(.system)
        } label: {
            Label("恢复默认", systemImage: "arrow.counterclockwise")
        }
    }

    private var appearanceModeBinding: Binding<AppAppearanceMode> {
        Binding(
            get: { appAppearanceMode },
            set: { setAppAppearanceMode($0) }
        )
    }
}

private struct ThemePreviewCard: View {
    let theme: AppTheme
    let previewPalette: ThemePalette
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                miniatureInterface
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(theme.title)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(previewPalette.textPrimary)
                        Spacer(minLength: 8)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(previewPalette.accent)
                        }
                    }
                    Text(theme.subtitle)
                        .font(.caption)
                        .foregroundStyle(previewPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                swatches
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(previewPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? previewPalette.accent : previewPalette.border, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
    }

    private var miniatureInterface: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 6)
                .fill(previewPalette.sidebarBackground)
                .frame(width: 48, height: 54)
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 5) {
                        Capsule()
                            .fill(previewPalette.accent)
                            .frame(width: 26, height: 5)
                        Capsule()
                            .fill(previewPalette.borderStrong)
                            .frame(width: 32, height: 4)
                        Capsule()
                            .fill(previewPalette.border)
                            .frame(width: 22, height: 4)
                    }
                    .padding(8)
                }

            VStack(alignment: .leading, spacing: 7) {
                Capsule()
                    .fill(previewPalette.textPrimary)
                    .frame(width: 60, height: 6)
                RoundedRectangle(cornerRadius: 6)
                    .fill(previewPalette.surfaceMuted)
                    .frame(height: 30)
                    .overlay {
                        HStack(alignment: .bottom, spacing: 3) {
                            ForEach([0.35, 0.70, 0.48, 0.88, 0.58, 0.76], id: \.self) { height in
                                Capsule()
                                    .fill(previewPalette.waveformPlayed)
                                    .frame(width: 4, height: 20 * height)
                            }
                        }
                    }
            }
        }
        .padding(8)
        .background(previewPalette.windowBackground, in: RoundedRectangle(cornerRadius: 8))
    }

    private var swatches: some View {
        HStack(spacing: 6) {
            swatch(previewPalette.windowBackground)
            swatch(previewPalette.surface)
            swatch(previewPalette.accent)
            swatch(previewPalette.textPrimary)
        }
    }

    private func swatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(color)
            .frame(width: 24, height: 16)
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(previewPalette.border, lineWidth: 1)
            }
    }
}
