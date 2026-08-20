import AppKit
import SwiftUI

struct GenerationParameterSidebarView: View {
    @Bindable var store: TaskStore
    @Environment(\.themePalette) private var palette
    @State private var isAdvancedParametersExpanded = false
    @State private var showVoiceLibrary = false
    @State private var voiceLibraryStartsWithEditor = false
    @State private var voicePlaybackController = AudioPlaybackController()
    @State private var isVoiceCardHovered = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    generationParameterHeader
                    Divider()
                }

                voiceParameterSection
                commonParameterSection
                advancedParameterSection
            }
            .padding(18)
        }
        .background(palette.sidebarBackground)
        .navigationTitle("生成参数")
        .onAppear {
            store.refreshVoicePresets()
        }
        .onDisappear {
            voicePlaybackController.stop()
        }
        .sheet(isPresented: $showVoiceLibrary) {
            VoiceLibrarySheet(store: store, startsWithEditor: voiceLibraryStartsWithEditor)
        }
    }

    private var generationParameterHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("生成参数")
                .font(.headline)

            Spacer()

            Button {
                store.resetGenerationParameters()
            } label: {
                Label("重置参数", systemImage: "arrow.counterclockwise")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("重置参数")
        }
    }

    private var voiceParameterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("音色")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            voicePresetPanel
        }
    }

    private var commonParameterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("常用")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                BoundedIntParameterRow(
                    title: "段间静音",
                    value: $store.splitSettings.silenceMilliseconds,
                    range: 0...5000,
                    step: 50,
                    suffix: "毫秒"
                )
                BoundedDoubleParameterRow(
                    title: "Temperature",
                    value: $store.generationSettings.temperature,
                    range: 0.1...2.0,
                    step: 0.1,
                    fractionDigits: 1
                )
                BoundedDoubleParameterRow(
                    title: "Top-p",
                    value: $store.generationSettings.topP,
                    range: 0.1...1.0,
                    step: 0.05,
                    fractionDigits: 2
                )
                BoundedIntParameterRow(
                    title: "Top-k",
                    value: $store.generationSettings.topK,
                    range: 1...100,
                    step: 1
                )
                BoundedDoubleParameterRow(
                    title: "Repetition penalty",
                    value: $store.generationSettings.repetitionPenalty,
                    range: 1.0...20.0,
                    step: 0.5,
                    fractionDigits: 1
                )
            }
        }
    }

    private var advancedParameterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                isAdvancedParametersExpanded.toggle()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isAdvancedParametersExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)

                    Text("高级")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isAdvancedParametersExpanded {
                AdvancedGenerationSettingsView(settings: $store.generationSettings)
                    .padding(.top, 2)
            }
        }
    }

    private var voicePresetPanel: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(currentVoiceTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(currentVoiceDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            voiceActionCluster
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(voiceCardBorderColor, lineWidth: isVoiceCardHovered ? 1.5 : 1)
        }
        .onHover { isVoiceCardHovered = $0 }
        .onTapGesture {
            openVoiceLibrary()
        }
    }

    private var voiceActionCluster: some View {
        HStack(spacing: 0) {
            Button {
                playCurrentVoice()
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 26, height: 24)
            }
            .disabled(currentVoiceAudioPath == nil)
            .help("试听音色")

            Divider()
                .frame(height: 16)

            ActionPopoverButton(
                title: "音色操作",
                systemImage: "ellipsis",
                showsTitle: false,
                items: [
                    ActionPopoverItem(
                        id: "select-voice-preset",
                        title: "选择音色",
                        systemImage: "rectangle.grid.2x2",
                        action: openVoiceLibrary
                    ),
                    ActionPopoverItem(
                        id: "clear-selected-voice",
                        title: "清除选择",
                        systemImage: "xmark.circle",
                        isDisabled: currentVoiceAudioPath == nil,
                        action: {
                            store.clearSelectedVoicePreset()
                            voicePlaybackController.stop()
                        }
                    )
                ]
            )
            .frame(width: 26, height: 24)
            .help("音色操作")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 3)
        .padding(.vertical, 3)
        .background(palette.surfaceMuted, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(isVoiceCardHovered ? palette.borderStrong : palette.border, lineWidth: 1)
        }
        .opacity(isVoiceCardHovered || currentVoiceAudioPath != nil ? 1 : 0.78)
        .fixedSize()
    }

    private var currentVoicePreset: VoicePreset? {
        store.voicePresets.first {
            $0.audioPath == store.generationSettings.voicePath
        }
    }

    private var currentVoiceTitle: String {
        if let currentVoicePreset {
            return currentVoicePreset.name
        }

        if !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "外部音频"
        }

        return "选择音色"
    }

    private var currentVoiceDetail: String {
        if let currentVoicePreset {
            return currentVoicePreset.fileName
        }

        if !store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: store.generationSettings.voicePath).lastPathComponent
        }

        return "生成前需要选择一个音色"
    }

    private var currentVoiceAudioPath: String? {
        let path = store.generationSettings.voicePath.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }

    private var voiceCardBorderColor: Color {
        if isVoiceCardHovered {
            return palette.accent
        }
        return palette.border
    }

    private func openVoiceLibrary() {
        voiceLibraryStartsWithEditor = false
        showVoiceLibrary = true
    }

    private func playCurrentVoice() {
        guard let path = currentVoiceAudioPath,
              let sound = NSSound(contentsOfFile: path, byReference: true) else { return }
        voicePlaybackController.play(sound)
    }
}
