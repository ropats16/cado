import XCTest
@testable import Cado

/// #58: summary styles. OpenRouter summaries can emphasise topics, decisions
/// and tasks, or a short brief; Apple Intelligence keeps the standard one.
final class SummaryStyleTests: XCTestCase {
    private let answer = """
        Decisions:
        - Ship Friday [T1]
        Action items:
        - Others: write the release note by Thursday [T2]
        Open questions:
        - None
        Discussion:
        - **Export:** CSV first, zip later [T1]
        Overview:
        The team will ship CSV export on Friday.
        """

    func testConfigDefaultsToStandardAndReadsUnknownAsStandard() throws {
        XCTAssertEqual(Config.defaults.summaryStyleChoice, .standard)
        var config = Config.defaults
        config.summaryStyle = "nonsense"
        XCTAssertEqual(config.summaryStyleChoice, .standard)
        config.summaryStyle = SummaryStyle.topics.rawValue
        let decoded = try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(config))
        XCTAssertEqual(decoded.summaryStyleChoice, .topics)
        let old = try JSONDecoder().decode(Config.self, from: Data(#"{"removeHesitations":true}"#.utf8))
        XCTAssertEqual(old.summaryStyleChoice, .standard, "Configs written before #58 keep the standard style")
    }

    func testEveryStyleHasAName() {
        XCTAssertEqual(SummaryStyle.allCases.map(\.displayName),
                       ["Standard", "Topic notes", "Decisions & tasks", "Executive brief"])
        for style in SummaryStyle.allCases { XCTAssertFalse(style.detail.isEmpty) }
    }

    func testCloudPromptsCarryTheStyleAndOnDeviceOnesIgnoreIt() {
        let standard = SummaryPrompts.passagePrompt("[T1] Me: hi", part: 1, of: 1, for: .openRouter)
        XCTAssertEqual(SummaryPrompts.passagePrompt("[T1] Me: hi", part: 1, of: 1, for: .openRouter, style: .standard), standard)
        for style in SummaryStyle.allCases where style != .standard {
            let prompt = SummaryPrompts.passagePrompt("[T1] Me: hi", part: 1, of: 1, for: .openRouter, style: style)
            XCTAssertNotEqual(prompt, standard, "\(style)")
            XCTAssertTrue(prompt.contains(style.guidance), "\(style)")
            let merge = SummaryPrompts.mergePrompt([MeetingSummary(decisions: ["A"])], for: .openRouter, style: style)
            XCTAssertTrue(merge.contains(style.guidance), "\(style)")
        }
        XCTAssertEqual(SummaryPrompts.passagePrompt("Me: hi", part: 1, of: 1, for: .onDevice, style: .brief),
                       SummaryPrompts.passagePrompt("Me: hi", part: 1, of: 1, for: .onDevice))
    }

    func testDecisionsAndTasksDropsDiscussionAndBriefKeepsListsShort() async throws {
        let decisions = OpenRouterSummarizer(model: "a/b", apiKey: "k",
                                             transport: FakeOpenRouterTransport([.response(200, FakeOpenRouterTransport.completion(answer))]), style: .decisions)
        let summary = try await decisions.summarize("[T1] Me: ship\n[T2] Others: ok", part: 1, of: 1)
        XCTAssertEqual(summary.decisions, ["Ship Friday [T1]"])
        XCTAssertEqual(summary.discussion, [])

        let many = (1...6).map { "- Point \($0) [T1]" }.joined(separator: "\n")
        let long = "Decisions:\n- None\nAction items:\n- None\nOpen questions:\n- None\nDiscussion:\n\(many)\nOverview:\nA lot."
        let brief = OpenRouterSummarizer(model: "a/b", apiKey: "k",
                                         transport: FakeOpenRouterTransport([.response(200, FakeOpenRouterTransport.completion(long))]), style: .brief)
        let short = try await brief.summarize("[T1] Me: hi", part: 1, of: 1)
        XCTAssertEqual(short.discussion.count, SummaryStyle.brief.maxPerSection)
    }

    func testTheNoteSaysWhichStyleWroteIt() {
        let outcome = SummaryOutcome(summary: MeetingSummary(overview: "Ship.", decisions: ["Ship [T1]"]))
        let standard = SummarySection.markdown(outcome, provider: .openRouter, model: "a/b")
        XCTAssertFalse(standard.contains("Style:"))
        let topics = SummarySection.markdown(outcome, provider: .openRouter, model: "a/b", style: .topics)
        XCTAssertTrue(topics.contains("_Style: Topic notes._"))
        XCTAssertEqual(SummarySection.markdown(outcome, provider: .openRouter, model: "a/b", style: .standard), standard)
    }

    @MainActor
    func testRegeneratingInAStyleAsksTheCatalogForThatStyle() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("style-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let note = dir.appendingPathComponent("m.md")
        try "---\nkind: meeting\n---\n\n**Me:** Ship it on Friday.\n\n**Others:** Agreed.\n".write(to: note, atomically: true, encoding: .utf8)
        let catalog = FakeSummarizerCatalog()
        let summaries = MeetingSummaries(catalog: catalog, provider: { .openRouter }, automatic: { true },
                                         style: { .standard })
        summaries.summarize(note, style: .decisions)
        summaries.summarize(note, style: .brief)   // already queued: ignored, keeps .decisions
        await summaries.settled()
        XCTAssertEqual(catalog.styles, [.decisions])
        summaries.summarize(note)
        await summaries.settled()
        XCTAssertEqual(catalog.styles, [.decisions, .standard], "Without one, the Settings style")
    }

    func testThePanelOffersStylesOnlyForOpenRouter() {
        let reading = NoteReading(Note(summary: NoteSummary(id: "m.md", title: "M", date: Date(), kind: NoteKind.meeting,
                                                            duration: nil, preview: "", url: URL(fileURLWithPath: "/tmp/m.md")),
                                       body: "**Me:** hi\n"), calendar: .current)
        let cloud = SummaryPanel.make(reading, state: nil, availability: .available, provider: .openRouter)
        XCTAssertEqual(cloud?.styles, SummaryStyle.allCases)
        let local = SummaryPanel.make(reading, state: nil, availability: .available, provider: .onDevice)
        XCTAssertEqual(local?.styles, [])
    }
}
