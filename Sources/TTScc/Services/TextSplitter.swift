import Foundation

public enum TextSplitterError: LocalizedError, Equatable {
    case invalidRange(minCharacters: Int, maxCharacters: Int)

    public var errorDescription: String? {
        switch self {
        case let .invalidRange(minCharacters, maxCharacters):
            "Invalid split range: minCharacters (\(minCharacters)) must be greater than 0 and maxCharacters (\(maxCharacters)) must be at least minCharacters."
        }
    }
}

public enum TextSplitter {
    private static let sentenceDelimiters = Set("。！？!?；;")
    private static let softDelimiters = Set("，,、：:")

    public static func split(
        _ text: String,
        minCharacters: Int = 1,
        maxCharacters: Int = 100
    ) throws -> [Segment] {
        guard minCharacters > 0, maxCharacters >= minCharacters else {
            throw TextSplitterError.invalidRange(minCharacters: minCharacters, maxCharacters: maxCharacters)
        }

        let normalized = normalize(text)
        guard !normalized.isEmpty else {
            return []
        }

        let units = sentenceUnits(from: normalized)
            .flatMap { splitOverlongUnit($0, maxCharacters: maxCharacters) }
        let chunks = pack(units, maxCharacters: maxCharacters)
        let merged = mergeShortTail(chunks, minCharacters: minCharacters, maxCharacters: maxCharacters)

        return merged.map { Segment(text: $0) }
    }

    private static func normalize(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .map { collapseAsciiWhitespaceRuns(in: $0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined()
    }

    private static func collapseAsciiWhitespaceRuns(in line: String) -> String {
        var collapsed = ""
        var isInWhitespaceRun = false

        for character in line {
            if character == " " || character == "\t" || character == "\u{000C}" || character == "\u{000B}" {
                if !isInWhitespaceRun {
                    collapsed.append(" ")
                    isInWhitespaceRun = true
                }
            } else {
                collapsed.append(character)
                isInWhitespaceRun = false
            }
        }

        return collapsed
    }

    private static func sentenceUnits(from text: String) -> [String] {
        splitPreservingDelimiters(text, delimiters: sentenceDelimiters)
    }

    private static func splitOverlongUnit(_ unit: String, maxCharacters: Int) -> [String] {
        guard unit.count > maxCharacters else {
            return [unit]
        }

        let softUnits = splitPreservingDelimiters(unit, delimiters: softDelimiters)
        let hardLimitedUnits = softUnits.flatMap { hardSplit($0, maxCharacters: maxCharacters) }

        return pack(hardLimitedUnits, maxCharacters: maxCharacters)
    }

    private static func splitPreservingDelimiters(_ text: String, delimiters: Set<Character>) -> [String] {
        var units: [String] = []
        var current = ""

        for character in text {
            current.append(character)
            if delimiters.contains(character) {
                units.append(current)
                current = ""
            }
        }

        if !current.isEmpty {
            units.append(current)
        }

        return units
    }

    private static func hardSplit(_ text: String, maxCharacters: Int) -> [String] {
        var chunks: [String] = []
        var current = ""

        for character in text {
            current.append(character)
            if current.count == maxCharacters {
                chunks.append(current)
                current = ""
            }
        }

        if !current.isEmpty {
            chunks.append(current)
        }

        return chunks
    }

    private static func pack(_ units: [String], maxCharacters: Int) -> [String] {
        var chunks: [String] = []
        var current = ""

        for unit in units where !unit.isEmpty {
            if current.isEmpty {
                current = unit
            } else if current.count + unit.count <= maxCharacters {
                current += unit
            } else {
                chunks.append(current)
                current = unit
            }
        }

        if !current.isEmpty {
            chunks.append(current)
        }

        return chunks
    }

    private static func mergeShortTail(
        _ chunks: [String],
        minCharacters: Int,
        maxCharacters: Int
    ) -> [String] {
        guard chunks.count > 1,
              let tail = chunks.last,
              tail.count < minCharacters
        else {
            return chunks
        }

        var merged = chunks
        let previousIndex = merged.count - 2
        let previous = merged[previousIndex]

        guard previous.count + tail.count <= maxCharacters else {
            return chunks
        }

        merged[previousIndex] = previous + tail
        merged.removeLast()
        return merged
    }
}
