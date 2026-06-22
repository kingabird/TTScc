import Foundation

public struct JobEvent: Codable, Equatable {
    public var type: String
    public var message: String?
    public var total: Int?
    public var index: Int?
    public var audio: String?
    public var output: String?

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
}
