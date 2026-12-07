import Foundation

public struct SplitSettings: Codable, Equatable {
    public var minCharacters: Int = 1
    public var maxCharacters: Int = 100
    public var silenceMilliseconds: Int = 250
}

public struct GenerationSettings: Codable, Equatable {
    public var voicePath: String = ""
    public var outputPath: String = ""
    public var modelDirectory: String = ""
    public var device: String = "auto"
    public var temperature: Double = 1.0
    public var topP: Double = 0.8
    public var topK: Int = 30
    public var numBeams: Int = 3
    public var repetitionPenalty: Double = 10.0
    public var lengthPenalty: Double = 1.0
    public var maxMelTokens: Int = 600
    public var emotionAudio: String?
    public var emotionText: String?
    public var emotionVector: String?
    public var emotionWeight: Double = 1.0

    public init() {}

    enum CodingKeys: String, CodingKey {
        case voicePath
        case outputPath
        case modelDirectory
        case device
        case temperature
        case topP
        case topK
        case numBeams
        case repetitionPenalty
        case lengthPenalty
        case maxMelTokens
        case emotionAudio
        case emotionText
        case emotionVector
        case emotionWeight
    }

    public init(from decoder: Decoder) throws {
        let defaults = GenerationSettings()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        voicePath = try container.decodeIfPresent(String.self, forKey: .voicePath) ?? defaults.voicePath
        outputPath = try container.decodeIfPresent(String.self, forKey: .outputPath) ?? defaults.outputPath
        modelDirectory = try container.decodeIfPresent(String.self, forKey: .modelDirectory) ?? defaults.modelDirectory
        device = try container.decodeIfPresent(String.self, forKey: .device) ?? defaults.device
        if device == "cuda" {
            device = defaults.device
        }
        temperature = try container.decodeIfPresent(Double.self, forKey: .temperature) ?? defaults.temperature
        topP = try container.decodeIfPresent(Double.self, forKey: .topP) ?? defaults.topP
        topK = try container.decodeIfPresent(Int.self, forKey: .topK) ?? defaults.topK
        numBeams = try container.decodeIfPresent(Int.self, forKey: .numBeams) ?? defaults.numBeams
        repetitionPenalty = try container.decodeIfPresent(Double.self, forKey: .repetitionPenalty) ?? defaults.repetitionPenalty
        lengthPenalty = try container.decodeIfPresent(Double.self, forKey: .lengthPenalty) ?? defaults.lengthPenalty
        maxMelTokens = try container.decodeIfPresent(Int.self, forKey: .maxMelTokens) ?? defaults.maxMelTokens
        emotionAudio = try container.decodeIfPresent(String.self, forKey: .emotionAudio)
        emotionText = try container.decodeIfPresent(String.self, forKey: .emotionText)
        emotionVector = try container.decodeIfPresent(String.self, forKey: .emotionVector)
        emotionWeight = try container.decodeIfPresent(Double.self, forKey: .emotionWeight) ?? defaults.emotionWeight
    }
}
