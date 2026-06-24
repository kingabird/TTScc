import Foundation

public struct TextStatistics: Equatable {
    public let characterCount: Int
    public let sentenceCount: Int

    public init(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        characterCount = trimmed.count

        guard !trimmed.isEmpty else {
            sentenceCount = 0
            return
        }

        sentenceCount = Self.countSentences(in: trimmed)
    }

    private static func countSentences(in text: String) -> Int {
        let delimiters = CharacterSet(charactersIn: "。！？!?；;")
        var count = 0
        var hasContentSinceDelimiter = false

        for scalar in text.unicodeScalars {
            if delimiters.contains(scalar) {
                count += 1
                hasContentSinceDelimiter = false
            } else if !CharacterSet.whitespacesAndNewlines.contains(scalar) {
                hasContentSinceDelimiter = true
            }
        }

        if hasContentSinceDelimiter {
            count += 1
        }

        return max(1, count)
    }
}
