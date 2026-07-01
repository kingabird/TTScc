import SwiftUI

struct AdvancedGenerationSettingsView: View {
    @Binding var settings: GenerationSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text("运算设备")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("运算设备", selection: $settings.device) {
                    Text("自动").tag("auto")
                    Text("MPS").tag("mps")
                    Text("CPU").tag("cpu")
                    Text("CUDA").tag("cuda")
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            BoundedIntParameterRow(
                title: "Num beams",
                value: $settings.numBeams,
                range: 1...10,
                step: 1
            )
            BoundedDoubleParameterRow(
                title: "Length penalty",
                value: $settings.lengthPenalty,
                range: 0.1...5.0,
                step: 0.1,
                fractionDigits: 1
            )
            BoundedIntParameterRow(
                title: "Max mel tokens",
                value: $settings.maxMelTokens,
                range: 100...3000,
                step: 50
            )
            optionalStringRow("Emotion audio", value: $settings.emotionAudio)
            optionalStringRow("Emotion text", value: $settings.emotionText)
            optionalStringRow("Emotion vector", value: $settings.emotionVector)
            BoundedDoubleParameterRow(
                title: "Emotion weight",
                value: $settings.emotionWeight,
                range: 0.0...1.0,
                step: 0.05,
                fractionDigits: 2
            )
        }
    }

    private func optionalStringRow(_ title: String, value: Binding<String?>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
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
                    .font(.caption.weight(.semibold))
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
                        .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Slider(value: boundedValue, in: range, step: step)
                .controlSize(.small)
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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isEditingValue {
                        TextField(title, value: boundedValue, format: .number)
                            .modifier(ParameterValueFieldModifier(width: suffix == nil ? 58 : 68))
                            .focused($isValueFieldFocused)
                            .onSubmit { isEditingValue = false }
                    } else {
                        Text(formattedValue)
                            .modifier(ParameterValueTextModifier(width: suffix == nil ? 58 : 68))
                            .contentShape(Rectangle())
                            .onTapGesture { isEditingValue = true }
                    }

                    if let suffix {
                        Text(suffix)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Slider(value: sliderValue, in: doubleRange, step: Double(step))
                .controlSize(.small)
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

struct ParameterValueFieldModifier: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.caption.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .frame(width: width)
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1)
            }
    }
}

struct ParameterValueTextModifier: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.caption.monospacedDigit())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.trailing)
            .frame(width: width, alignment: .trailing)
    }
}
