import Foundation

public enum TextFileImporter {
    public enum ImportError: LocalizedError {
        case invalidFileURL

        public var errorDescription: String? {
            switch self {
            case .invalidFileURL:
                return "无法读取拖拽的文本文件。"
            }
        }
    }

    public static func loadText(from url: URL) throws -> String {
        var usedEncoding = String.Encoding.utf8
        return try String(contentsOf: url, usedEncoding: &usedEncoding)
    }

    public static func loadText(fromDroppedFileURLItem item: Any) throws -> String {
        if let url = item as? URL {
            return try loadText(from: url)
        }

        if let data = item as? Data,
           let urlString = String(data: data, encoding: .utf8),
           let url = URL(string: urlString) {
            return try loadText(from: url)
        }

        throw ImportError.invalidFileURL
    }
}
