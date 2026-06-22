import Foundation

public struct SplitSettings: Codable, Equatable {
    public var minCharacters: Int = 1
    public var maxCharacters: Int = 100
    public var silenceMilliseconds: Int = 250
}

public struct GenerationSettings: Codable, Equatable {
    public var voicePath: String = ""
    public var outputPath: String = ""
    public var modelDirectory: String = AppPaths.defaultModelDirectory.path
    public var device: String = "mps"
    public var temperature: Double?
    public var topP: Double?
    public var topK: Int?
    public var numBeams: Int?
    public var repetitionPenalty: Double?
    public var lengthPenalty: Double?
    public var maxMelTokens: Int?
    public var emotionAudio: String?
    public var emotionText: String?
    public var emotionVector: String?
    public var emotionWeight: Double?
}
