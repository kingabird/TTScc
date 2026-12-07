import AppKit
import SwiftUI

struct AdvancedGenerationSettingsView: View {
    @Binding var settings: GenerationSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text("运算设备")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Picker("运算设备", selection: $settings.device) {
                    Text("自动").tag("auto")
                    Text("GPU").tag("mps")
                    Text("CPU").tag("cpu")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity, alignment: .leading)
                parameterNote("GPU 使用 Apple MPS，默认自动。")
            }

            BoundedIntParameterRow(
                title: "Num beams",
                value: $settings.numBeams,
                range: 1...10,
                step: 1
            )
            parameterNote("候选越多，耗时和内存占用越高。")
            BoundedDoubleParameterRow(
                title: "Length penalty",
                value: $settings.lengthPenalty,
                range: -2.0...2.0,
                step: 0.1,
                fractionDigits: 1
            )
            parameterNote("多候选时：正值偏长，负值偏短。")
            BoundedIntParameterRow(
                title: "Max mel tokens",
                value: $settings.maxMelTokens,
                range: 50...1815,
                step: 5
            )
            parameterNote("语音生成长度上限，过小可能截断。")
            parameterNote("情绪来源三选一，留空沿用原音色。")
            optionalStringRow("Emotion audio", value: $settings.emotionAudio)
            parameterNote("填写情绪参考音频的完整路径。")
            optionalStringRow("Emotion text", value: $settings.emotionText)
            parameterNote("描述情绪，如“平静、温柔”。")
            optionalStringRow("Emotion vector", value: $settings.emotionVector)
            parameterNote("8 个 0～1 数值，悬停查看顺序。", detail: "JSON 数组，例如 [0,0,0,0,0,0,0,0.5]。依次为高兴、愤怒、悲伤、恐惧、反感、低落、惊讶、自然。")
            BoundedDoubleParameterRow(
                title: "Emotion weight",
                value: $settings.emotionWeight,
                range: 0.0...1.0,
                step: 0.05,
                fractionDigits: 2
            )
            parameterNote("情绪引导强度，仅填情绪来源时生效。")
        }
    }

    private func parameterNote(_ text: String, detail: String? = nil) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(detail ?? text)
    }

    private func optionalStringRow(_ title: String, value: Binding<String?>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(title, text: Binding(
                get: { value.wrappedValue ?? "" },
                set: { value.wrappedValue = $0.isEmpty ? nil : $0 }
            ))
            .textFieldStyle(.roundedBorder)
        }
    }
}

struct BoundedDoubleParameterRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var fractionDigits: Int = 1
    var suffix: String?
    @State private var isEditingValue = false
    @FocusState private var isValueFieldFocused: Bool

    private var boundedValue: Binding<Double> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    private var formattedValue: String {
        String(format: "%.\(fractionDigits)f", value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isEditingValue {
                        TextField(
                            title,
                            value: boundedValue,
                            format: .number.precision(.fractionLength(fractionDigits))
                        )
                        .modifier(ParameterValueFieldModifier(width: suffix == nil ? 58 : 68))
                        .focused($isValueFieldFocused)
                        .background {
                            ParameterValueOutsideClickMonitor(isEnabled: isEditingValue) {
                                isEditingValue = false
                            }
                        }
                        .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            PlainParameterSlider(value: boundedValue, in: range, step: step)
        }
        .onChange(of: isEditingValue) { _, isEditing in
            if isEditing {
                isValueFieldFocused = true
            }
        }
        .onChange(of: isValueFieldFocused) { _, isFocused in
            if !isFocused {
                isEditingValue = false
            }
        }
    }
}

struct BoundedIntParameterRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    var suffix: String?
    @State private var isEditingValue = false
    @FocusState private var isValueFieldFocused: Bool

    private var boundedValue: Binding<Int> {
        Binding(
            get: { value },
            set: { value = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    private var doubleRange: ClosedRange<Double> {
        Double(range.lowerBound)...Double(range.upperBound)
    }

    private var sliderValue: Binding<Double> {
        Binding(
            get: { Double(value) },
            set: { newValue in
                let stepValue = max(Double(step), 1)
                let lowerBound = Double(range.lowerBound)
                let snappedValue = lowerBound + ((newValue - lowerBound) / stepValue).rounded() * stepValue
                value = min(max(Int(snappedValue), range.lowerBound), range.upperBound)
            }
        )
    }

    private var formattedValue: String {
        "\(value)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isEditingValue {
                        TextField(title, value: boundedValue, format: .number)
                            .modifier(ParameterValueFieldModifier(width: suffix == nil ? 58 : 68))
                            .focused($isValueFieldFocused)
                            .background {
                                ParameterValueOutsideClickMonitor(isEnabled: isEditingValue) {
                                    isEditingValue = false
                                }
                            }
                            .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            PlainParameterSlider(value: sliderValue, in: doubleRange, step: Double(step))
        }
        .onChange(of: isEditingValue) { _, isEditing in
            if isEditing {
                isValueFieldFocused = true
            }
        }
        .onChange(of: isValueFieldFocused) { _, isFocused in
            if !isFocused {
                isEditingValue = false
            }
        }
    }
}

private struct PlainParameterSlider: NSViewRepresentable {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    @Environment(\.themePalette) private var palette

    init(value: Binding<Double>, in range: ClosedRange<Double>, step: Double) {
        _value = value
        self.range = range
        self.step = step
    }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(
            value: value,
            minValue: range.lowerBound,
            maxValue: range.upperBound,
            target: context.coordinator,
            action: #selector(Coordinator.valueChanged(_:))
        )
        configure(slider)
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.parent = self
        configure(slider)
        if abs(slider.doubleValue - value) > 0.000_001 {
            slider.doubleValue = value
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    private func configure(_ slider: NSSlider) {
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        slider.controlSize = .small
        slider.sliderType = .linear
        slider.isContinuous = true
        slider.numberOfTickMarks = 0
        slider.allowsTickMarkValuesOnly = false
        slider.trackFillColor = NSColor(palette.accent)
    }

    private func snappedValue(_ rawValue: Double) -> Double {
        let clampedValue = min(max(rawValue, range.lowerBound), range.upperBound)
        guard step > 0 else { return clampedValue }

        let offset = clampedValue - range.lowerBound
        let snappedOffset = (offset / step).rounded() * step
        return min(max(range.lowerBound + snappedOffset, range.lowerBound), range.upperBound)
    }

    final class Coordinator: NSObject {
        var parent: PlainParameterSlider

        init(parent: PlainParameterSlider) {
            self.parent = parent
        }

        @objc func valueChanged(_ sender: NSSlider) {
            let newValue = parent.snappedValue(sender.doubleValue)
            parent.value = newValue
            if abs(sender.doubleValue - newValue) > 0.000_001 {
                sender.doubleValue = newValue
            }
        }
    }
}

private enum ParameterValueLayout {
    static let height: CGFloat = 22
}

private struct ParameterValueOutsideClickMonitor: NSViewRepresentable {
    let isEnabled: Bool
    let onClickOutside: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.view = view
        if isEnabled {
            context.coordinator.startMonitor()
        } else {
            context.coordinator.stopMonitor()
        }
    }

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        coordinator.stopMonitor()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator {
        var parent: ParameterValueOutsideClickMonitor
        weak var view: NSView?
        private var monitor: Any?

        init(parent: ParameterValueOutsideClickMonitor) {
            self.parent = parent
        }

        deinit {
            stopMonitor()
        }

        func startMonitor() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                guard let self, let view, parent.isEnabled, event.window === view.window else {
                    return event
                }

                let location = view.convert(event.locationInWindow, from: nil)
                if !view.bounds.contains(location) {
                    DispatchQueue.main.async {
                        self.parent.onClickOutside()
                    }
                }

                return event
            }
        }

        func stopMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}

struct ParameterValueFieldModifier: ViewModifier {
    let width: CGFloat
    @Environment(\.themePalette) private var palette

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.callout.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .frame(width: width, height: ParameterValueLayout.height, alignment: .trailing)
            .background(palette.surfaceMuted, in: RoundedRectangle(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(palette.border, lineWidth: 1)
            }
    }
}

struct ParameterValueTextModifier: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.callout.monospacedDigit())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .frame(width: width, height: ParameterValueLayout.height, alignment: .trailing)
    }
}
