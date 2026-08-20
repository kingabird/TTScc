import Foundation

enum TextDocumentExportActions {
    static func exportSelectedTranscript(
        from store: TaskStore,
        draftState: AudioReviewDraftState,
        onResult: (String?) -> Void
    ) {
        let transcript = selectedTranscript(
            generatedAudios: store.generatedAudios,
            draftState: draftState
        )
        guard !transcript.isEmpty else {
            onResult("至少选择一条有文本的分段后再导出文稿。")
            return
        }
        guard let url = FilePanel.savePlainText(defaultName: defaultFilename(for: transcript)) else { return }

        do {
            guard let data = transcript.data(using: .utf8) else {
                throw CocoaError(.fileWriteInapplicableStringEncoding)
            }
            try data.write(to: url, options: .atomic)
            onResult(nil)
        } catch {
            onResult(error.localizedDescription)
        }
    }

    static func hasSelectedTranscript(
        generatedAudios: [GeneratedAudio],
        draftState: AudioReviewDraftState
    ) -> Bool {
        !selectedTranscript(generatedAudios: generatedAudios, draftState: draftState).isEmpty
    }

    static func selectedTranscript(
        generatedAudios: [GeneratedAudio],
        draftState: AudioReviewDraftState
    ) -> String {
        var paragraphs: [String] = []
        for audio in generatedAudios {
            if audio.isSelected {
                let text = draftState.textOverrides[audio.id] ?? audio.text
                let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedText.isEmpty {
                    paragraphs.append(trimmedText)
                }
            }

            for draft in draftState.insertedDrafts where draft.afterAudioID == audio.id && draft.isSelected {
                let trimmedText = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmedText.isEmpty {
                    paragraphs.append(trimmedText)
                }
            }
        }
        return paragraphs.joined(separator: "\n\n")
    }

    static func defaultFilename(
        for transcript: String,
        date: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"

        let prefix = transcript
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(12)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return "\(formatter.string(from: date))-\(prefix).txt"
    }
}
