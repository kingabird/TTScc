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
    public var waveformPeaks: [Double]
    public var waveformSourceModifiedAt: Date?

    public init(
        id: UUID = UUID(),
        segmentID: Segment.ID,
        ordinal: Int,
        text: String,
        audioPath: String? = nil,
        isSelected: Bool = true,
        status: Status = .pending,
        errorMessage: String? = nil,
        waveformPeaks: [Double] = [],
        waveformSourceModifiedAt: Date? = nil
    ) {
        self.id = id
        self.segmentID = segmentID
        self.ordinal = ordinal
        self.text = text
        self.audioPath = audioPath
        self.isSelected = isSelected
        self.status = status
        self.errorMessage = errorMessage
        self.waveformPeaks = waveformPeaks
        self.waveformSourceModifiedAt = waveformSourceModifiedAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case segmentID
        case ordinal
        case text
        case audioPath
        case isSelected
        case status
        case errorMessage
        case waveformPeaks
        case waveformSourceModifiedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        segmentID = try container.decode(Segment.ID.self, forKey: .segmentID)
        ordinal = try container.decode(Int.self, forKey: .ordinal)
        text = try container.decode(String.self, forKey: .text)
        audioPath = try container.decodeIfPresent(String.self, forKey: .audioPath)
        isSelected = try container.decode(Bool.self, forKey: .isSelected)
        status = try container.decode(Status.self, forKey: .status)
        errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        waveformPeaks = try container.decodeIfPresent([Double].self, forKey: .waveformPeaks) ?? []
        waveformSourceModifiedAt = try container.decodeIfPresent(Date.self, forKey: .waveformSourceModifiedAt)
    }
}
