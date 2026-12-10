import Foundation

/// One note's conversation in the Library's Chat tab (#58): the questions
/// and grounded answers so far, the draft question, and why the last one
/// failed. Lives while the Library window is open (`LibraryViewModel` keeps
/// one per note); never written to the note.
@MainActor
final class TranscriptChatSession: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published var draft = ""
    @Published private(set) var isAnswering = false
    @Published private(set) var problem: String?

    /// The note's turns, as the Library reads them; updated when the note changes.
    var turns: [(speaker: MeetingSpeaker, text: String)]
    private let source: TranscriptChatSource

    init(turns: [(speaker: MeetingSpeaker, text: String)], source: TranscriptChatSource) {
        self.turns = turns
        self.source = source
    }

    /// Why chat can't run here (read live: Settings can change meanwhile).
    var unavailableReason: String? {
        if case .unavailable(let reason) = source.chatAvailability { return reason.explanation }
        return nil
    }

    /// A question can be sent now: nothing under way and chat available.
    var canAsk: Bool { !isAnswering && unavailableReason == nil }

    /// Asks `question` (the draft when nil). The answer is added when it
    /// comes; on failure the question stays (and goes back in the draft) so
    /// it can be sent again.
    func ask(_ question: String? = nil) async {
        let question = (question ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, canAsk else { return }
        let history = messages
        messages.append(ChatMessage(role: .user, text: question))
        draft = ""
        problem = nil
        isAnswering = true
        defer { isAnswering = false }
        let transcript = TranscriptChatPrompts.transcript(turns)
        nonisolated(unsafe) let source = source
        do {
            // Reading the key can block on the Keychain: off the main actor.
            nonisolated(unsafe) let made = await Task.detached { source.makeChat() }.value
            guard let chat = made else {
                throw SummarizerError.unavailable(.notSetUp(unavailableReason ?? OpenRouterSetup.noKeySentence))
            }
            let answer = try await chat.answer(question, history: history, transcript: transcript)
            messages.append(ChatMessage(role: .assistant, text: answer))
        } catch {
            problem = (error as? SummarizerError)?.chatExplanation ?? "Couldn't answer right now. Try again."
            draft = question
        }
    }

    /// Starts over.
    func clear() {
        guard !isAnswering else { return }
        messages = []
        problem = nil
    }

    /// The conversation as plain text, for Copy.
    var conversationText: String {
        messages.map { ($0.role == .user ? "Q: " : "A: ") + $0.text }.joined(separator: "\n\n")
    }
}
