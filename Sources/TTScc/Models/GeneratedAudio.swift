import Foundation

public struct GeneratedAudio: Identifiable, Codable, Equatable {
    public enum Status: String, Codable, Equatable {
        case pending
        case running
        case completed
        case failed
    }

    public var id: UUID
    public var segmentID: Segment.ID
    public var ordinal: Int
    public var text: String
    public var audioPath: String?
    public var isSelected: Bool
    public var status: Status
    public var errorMessage: String?

    public init(
        id: UUID = UUID(),
        segmentID: Segment.ID,
        ordinal: Int,
        text: String,
        audioPath: String? = nil,
        isSelected: Bool = true,
        status: Status = .pending,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.segmentID = segmentID
        self.ordinal = ordinal
        self.text = text
        self.audioPath = audioPath
        self.isSelected = isSelected
        self.status = status
        self.errorMessage = errorMessage
    }
}
