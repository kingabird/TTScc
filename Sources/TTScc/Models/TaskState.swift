import Foundation

public enum WizardStep: String, Codable, Equatable, CaseIterable {
    case `import`
    case edit
    case generate
}

public enum GenerationPhase: String, Codable, Equatable {
    case idle
    case splitting
    case generatingSegments
    case awaitingConcat
    case concatenating
    case completed
    case failed
    case cancelled
}
