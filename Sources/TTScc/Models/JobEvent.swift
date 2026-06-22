import Foundation

public struct JobEvent: Codable, Equatable {
    public var type: String
    public var message: String?
    public var total: Int?
    public var index: Int?
    public var audio: String?
    public var output: String?

    private enum CodingKeys: String, CodingKey {
        case type
        case message
        case total
        case index
        case audio
        case output
    }

    public init(
        type: String,
        message: String? = nil,
        total: Int? = nil,
        index: Int? = nil,
        audio: String? = nil,
        output: String? = nil
    ) {
        self.type = type
        self.message = message
        self.total = total
        self.index = index
        self.audio = audio
        self.output = output
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        message = try container.decodeIfPresent(String.self, forKey: .message)
        total = container.decodeFlexibleIntIfPresent(forKey: .total)
        index = container.decodeFlexibleIntIfPresent(forKey: .index)
        audio = try container.decodeIfPresent(String.self, forKey: .audio)
        output = try container.decodeIfPresent(String.self, forKey: .output)
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleIntIfPresent(forKey key: Key) -> Int? {
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return Int(value)
        }
        return nil
    }
}
