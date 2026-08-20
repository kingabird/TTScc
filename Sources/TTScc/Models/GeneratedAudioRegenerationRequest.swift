import Foundation

public struct PendingGeneratedAudioDraft: Identifiable, Equatable {
    public let id: UUID
    public let afterAudioID: GeneratedAudio.ID
    public var text: String
    public var isSelected: Bool

    public init(
        id: UUID = UUID(),
        afterAudioID: GeneratedAudio.ID,
        text: String = "",
        isSelected: Bool = true
    ) {
        self.id = id
        self.afterAudioID = afterAudioID
        self.text = text
        self.isSelected = isSelected
    }
}

public struct GeneratedAudioRegenerationRequest: Equatable {
    public var textOverrides: [GeneratedAudio.ID: String]
    public var insertedDrafts: [PendingGeneratedAudioDraft]

    public init(
        textOverrides: [GeneratedAudio.ID: String] = [:],
        insertedDrafts: [PendingGeneratedAudioDraft] = []
    ) {
        self.textOverrides = textOverrides
        self.insertedDrafts = insertedDrafts
    }
}

struct AudioReviewDraftState {
    var textOverrides: [GeneratedAudio.ID: String] = [:]
    var insertedDrafts: [PendingGeneratedAudioDraft] = []

    func regenerationRequest() -> GeneratedAudioRegenerationRequest {
        GeneratedAudioRegenerationRequest(
            textOverrides: textOverrides,
            insertedDrafts: insertedDrafts
        )
    }

    mutating func removeSubmittedSelections(selectedAudioIDs: Set<GeneratedAudio.ID>) {
        textOverrides = textOverrides.filter { !selectedAudioIDs.contains($0.key) }
        insertedDrafts.removeAll {
            $0.isSelected && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}
