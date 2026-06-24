import Foundation

public struct VoicePreset: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var audioPath: String
    public var createdAt: Date
    public var updatedAt: Date

    public var fileName: String {
        URL(fileURLWithPath: audioPath).lastPathComponent
    }

    public init(
        id: UUID = UUID(),
        name: String,
        audioPath: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.audioPath = audioPath
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
