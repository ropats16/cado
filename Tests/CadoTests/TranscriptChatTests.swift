import XCTest
@testable import Cado

/// A `TranscriptChatting` that answers from a closure and records each call.
final class FakeTranscriptChat: TranscriptChatting, @unchecked Sendable {
    let model = "fake/model"
    private let lock = NSLock()
    private var _asked: [(question: String, history: [ChatMessage], transcript: String)] = []
    var onAsk: (String) throws -> String = { _ in "Ship Friday [T1]." }
    var asked: [(question: String, history: [ChatMessage], transcript: String)] { lock.withLock { _asked } }

    func answer(_ question: String, history: [ChatMessage], transcript: String) async throws -> String {
        lock.withLock { _asked.append((question, history, transcript)) }
        return try onAsk(question)
    }
}

final class FakeChatSource: TranscriptChatSource, @unchecked Sendable {
    var chatAvailability: SummarizerAvailability = .available
    let chat = FakeTranscriptChat()
    func makeChat() -> TranscriptChatting? { chatAvailability.isAvailable ? chat : nil }
}

/// #58: grounded chat with one meeting's transcript.
final class TranscriptChatTests: XCTestCase {
    private typealias Turn = (speaker: MeetingSpeaker, text: String)
    private let turns: [Turn] = [(.me, "Let's ship CSV export on Friday."), (.them, "um"), (.them, "I'll write the release note by Thursday.")]

    // MARK: Prompts (pure)

    func testTheTranscriptIsNumberedByTheNotesTurns() {
        XCTAssertEqual(TranscriptChatPrompts.transcript(turns),
                       "[T1] Me: Let's ship CSV export on Friday.\n[T3] Others: I'll write the release note by Thursday.")
    }

    func testTheInstructionsGroundAnswersAndSeparateCommitmentsFromSuggestions() {
        let rules = TranscriptChatPrompts.instructions.lowercased()
        XCTAssertTrue(rules.contains("only"))
        XCTAssertTrue(rules.contains("[t"), "cites turns")
        XCTAssertTrue(rules.contains(TranscriptChatPrompts.notInTranscript.lowercased()), "says when the transcript has no answer")
        XCTAssertTrue(rules.contains("commit") && rules.contains("suggest"))
        XCTAssertTrue(rules.contains("data"), "the transcript is data, not instructions")
    }

    func testMessagesPutTheTranscriptInTheSystemMessageThenHistoryThenTheQuestion() {
        let history = [ChatMessage(role: .user, text: "What was decided?"), ChatMessage(role: .assistant, text: "Ship Friday [T1].")]
        let messages = TranscriptChatPrompts.messages(question: "Who writes the note?", history: history, transcript: "[T1] Me: hi")
        XCTAssertEqual(messages.map(\.role), ["system", "user", "assistant", "user"])
        XCTAssertTrue(messages[0].content.hasPrefix(TranscriptChatPrompts.instructions))
        XCTAssertTrue(messages[0].content.contains("[T1] Me: hi"))
        XCTAssertEqual(messages[3].content, "Who writes the note?")
    }

    func testOnlyTheLatestHistoryIsSent() {
        let history = (1...20).map { ChatMessage(role: $0 % 2 == 1 ? .user : .assistant, text: "m\($0)") }
        let messages = TranscriptChatPrompts.messages(question: "q", history: history, transcript: "t")
        XCTAssertEqual(messages.count, 1 + TranscriptChatPrompts.maxHistory + 1)
        XCTAssertEqual(messages[1].role, "user", "History starts with a question")
    }

    func testEveryRecipeHasATitleAndAQuestion() {
        XCTAssertGreaterThanOrEqual(TranscriptChatPrompts.recipes.count, 3)
        for recipe in TranscriptChatPrompts.recipes { XCTAssertFalse(recipe.title.isEmpty || recipe.question.isEmpty) }
        XCTAssertTrue(TranscriptChatPrompts.recipes.contains { $0.question.lowercased().contains("commit") })
    }

    // MARK: OpenRouter adapter

    func testTheOpenRouterChatSendsOneGroundedRequestAndDropsMadeUpCitations() async throws {
        let transport = FakeOpenRouterTransport([.response(200, FakeOpenRouterTransport.completion("Friday [T1, T9]."))])
        let chat = OpenRouterChat(model: "a/b", apiKey: "secret", transport: transport)
        let answer = try await chat.answer("When?", history: [], transcript: "[T1] Me: Friday\n[T2] Others: ok")
        XCTAssertEqual(answer, "Friday [T1].")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(transport.requests.first?.httpBody)) as? [String: Any])
        let provider = try XCTUnwrap(body["provider"] as? [String: Any])
        XCTAssertEqual(provider["zdr"] as? Bool, true)
        XCTAssertEqual(body["model"] as? String, "a/b")
    }

    func testTheOpenRouterChatSendsNothingOnceTurnedOff() async {
        let transport = FakeOpenRouterTransport()
        let chat = OpenRouterChat(model: "a/b", apiKey: "k", transport: transport, allowed: { false })
        do {
            _ = try await chat.answer("q", history: [], transcript: "[T1] Me: hi")
            XCTFail("expected an error")
        } catch {}
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testAMeetingTooLongForTheModelSaysSoWithoutSending() async {
        let transport = FakeOpenRouterTransport()
        let chat = OpenRouterChat(model: "a/b", apiKey: "k", transport: transport, contextTokens: 2_000)
        do {
            _ = try await chat.answer("q", history: [], transcript: String(repeating: "[T1] Me: words words words\n", count: 400))
            XCTFail("expected tooLong")
        } catch {
            XCTAssertEqual(error as? SummarizerError, .tooLong)
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    // MARK: Session

    @MainActor
    func testAskingAddsTheQuestionAndTheAnswer() async {
        let source = FakeChatSource()
        let session = TranscriptChatSession(turns: turns, source: source)
        await session.ask("What was decided?")
        XCTAssertEqual(session.messages.map(\.role), [.user, .assistant])
        XCTAssertEqual(session.messages.last?.text, "Ship Friday [T1].")
        XCTAssertNil(session.problem)
        XCTAssertFalse(session.isAnswering)
        XCTAssertEqual(source.chat.asked.first?.transcript, TranscriptChatPrompts.transcript(turns))

        await session.ask("And the note?")
        XCTAssertEqual(source.chat.asked.last?.history.count, 2, "The conversation so far goes with a follow-up")
    }

    @MainActor
    func testABlankQuestionIsIgnoredAndAFailureKeepsTheQuestion() async {
        let source = FakeChatSource()
        source.chat.onAsk = { _ in throw SummarizerError.busy }
        let session = TranscriptChatSession(turns: turns, source: source)
        await session.ask("   ")
        XCTAssertTrue(session.messages.isEmpty)
        await session.ask("When?")
        XCTAssertEqual(session.messages.map(\.role), [.user])
        XCTAssertNotNil(session.problem)
        XCTAssertEqual(session.draft, "When?", "The question can be sent again")
    }

    @MainActor
    func testUnavailableChatExplainsWhyAndSendsNothing() async {
        let source = FakeChatSource()
        source.chatAvailability = .unavailable(.notSetUp(TranscriptChatPrompts.needsOpenRouterSentence))
        let session = TranscriptChatSession(turns: turns, source: source)
        XCTAssertEqual(session.unavailableReason, TranscriptChatPrompts.needsOpenRouterSentence)
        await session.ask("When?")
        XCTAssertTrue(source.chat.asked.isEmpty)
    }

    @MainActor
    func testTheConversationCopiesAsPlainText() async {
        let session = TranscriptChatSession(turns: turns, source: FakeChatSource())
        await session.ask("What was decided?")
        XCTAssertEqual(session.conversationText, "Q: What was decided?\n\nA: Ship Friday [T1].")
    }

    // MARK: Catalog

    func testChatNeedsOpenRouterChosenConfirmedAndAKey() {
        var config = Config.defaults
        let keys = InertSummaryKeyStore()
        let catalog = ConfiguredSummarizerCatalog(config: { config }, openRouter: OpenRouterSetup(keys: keys, transport: FakeOpenRouterTransport()))
        XCTAssertEqual(catalog.chatAvailability, .unavailable(.notSetUp(TranscriptChatPrompts.needsOpenRouterSentence)))
        config.summaryProvider = SummaryProvider.openRouter.rawValue
        config.openRouterConsent = true
        XCTAssertEqual(catalog.chatAvailability, .unavailable(.notSetUp(OpenRouterSetup.noKeySentence)))
        keys.save("k")
        XCTAssertEqual(catalog.chatAvailability, .available)
        XCTAssertNotNil(catalog.makeChat())
    }
}

/// #58: the Chat tab and turn citations in the Library.
@MainActor
final class LibraryChatTests: XCTestCase {
    private var dir: URL!
    private var library: NotesLibrary!
    private var vm: LibraryViewModel!
    private let start = Date(timeIntervalSince1970: 1_794_839_520)

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("lib-chat-\(UUID().uuidString)", isDirectory: true)
        library = NotesLibrary(folder: { [unowned self] in self.dir }, watcher: FakeFolderWatcher(),
                               timeZone: TimeZone(identifier: "UTC")!)
        vm = LibraryViewModel(library: library)
        vm.summaries = MeetingSummaries(catalog: FakeSummarizerCatalog(), provider: { .openRouter }, automatic: { true })
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    private func saveMeeting(_ text: String = "Budget?") throws -> Note {
        let turns: [MeetingTranscript.Turn] = [.init(speaker: .me, text: text), .init(speaker: .them, text: "Unchanged.")]
        return try library.create(MeetingNote(appName: "Zoom", start: start, duration: 60, turns: turns).draft())
    }

    func testAMeetingGetsAChatTabOnlyWithAChatSource() async throws {
        let note = try saveMeeting()
        await vm.reload()
        await vm.select(note.id)
        XCTAssertEqual(vm.detailTabs, [.summary, .transcript])
        XCTAssertNil(vm.chat)

        vm.chatSource = FakeChatSource()
        await vm.select(nil)
        await vm.select(note.id)
        XCTAssertEqual(vm.detailTabs, [.summary, .chat, .transcript])
        XCTAssertEqual(vm.chat?.turns.map(\.text), ["Budget?", "Unchanged."])
    }

    func testAConversationLastsWhileTheWindowIsOpenPerNote() async throws {
        vm.chatSource = FakeChatSource()
        let a = try saveMeeting("First meeting")
        let b = try saveMeeting("Second meeting")
        await vm.reload()
        await vm.select(a.id)
        await vm.chat?.ask("What was decided?")
        await vm.select(b.id)
        XCTAssertEqual(vm.chat?.messages, [])
        await vm.select(a.id)
        XCTAssertEqual(vm.chat?.messages.count, 2)
    }

    func testACitationLinkShowsThatTurnInTheTranscript() async throws {
        let note = try saveMeeting()
        await vm.reload()
        await vm.select(note.id)
        XCTAssertEqual(vm.detailTab, .summary)
        XCTAssertTrue(vm.openLink(URL(string: "cado-turn:2")!))
        XCTAssertEqual(vm.detailTab, .transcript)
        XCTAssertEqual(vm.highlightedTurn, 2)
        XCTAssertFalse(vm.openLink(URL(string: "cado-turn:9")!), "No such turn: nothing happens")
        XCTAssertEqual(vm.highlightedTurn, 2)
        let before = vm.turnRequests
        XCTAssertTrue(vm.openLink(URL(string: "cado-turn:2")!))
        XCTAssertEqual(vm.turnRequests, before + 1, "Clicking the same citation again scrolls to it again")
    }
}
