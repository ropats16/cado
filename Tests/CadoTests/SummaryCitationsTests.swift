import XCTest
@testable import Cado

/// #58: transcript turns are numbered `[T#]` for cloud models, summaries and
/// chat answers cite them, and the Library turns a citation into a link that
/// jumps to that turn. Notes keep plain `[T#]` text.
final class SummaryCitationsTests: XCTestCase {
    private typealias Turn = (speaker: MeetingSpeaker, text: String)

    // MARK: Numbering the transcript

    func testNumberedLinesKeepTheNoteTurnNumbersWhenCleaningDropsATurn() {
        let turns: [Turn] = [(.me, "Hello"), (.them, "um uh"), (.them, "Ship it on Friday.")]
        let lines = TranscriptChunker.numberedLines(HesitationFilter.cleanNumberedTurns(turns))
        XCTAssertEqual(lines, ["[T1] Me: Hello", "[T3] Others: Ship it on Friday."],
                       "Numbers are the note's turn positions, so a citation finds the same turn in the Library")
    }

    func testALongNumberedTurnKeepsItsNumberAndSpeakerInEveryPiece() {
        let long = Array(repeating: "This is a sentence about the plan.", count: 40).joined(separator: " ")
        let passages = TranscriptChunker.passages(["[T7] Others: " + long], maxTokens: 120)
        XCTAssertGreaterThan(passages.count, 1)
        for passage in passages {
            for line in passage.components(separatedBy: "\n") { XCTAssertTrue(line.hasPrefix("[T7] Others: "), line) }
        }
    }

    func testThePipelineNumbersTurnsOnlyForASummarizerThatCites() async throws {
        let plain = FakeSummarizer()
        _ = try await SummaryPipeline(summarizer: plain).run([(.me, "Hello there"), (.them, "Hi")])
        XCTAssertEqual(plain.passages, ["Me: Hello there\nOthers: Hi"])

        let citing = FakeSummarizer()
        citing.citesTurns = true
        _ = try await SummaryPipeline(summarizer: citing).run([(.me, "Hello there"), (.them, "Hi")])
        XCTAssertEqual(citing.passages, ["[T1] Me: Hello there\n[T2] Others: Hi"])
    }

    func testThePipelineDropsCitationsOfTurnsThatDontExist() async throws {
        let citing = FakeSummarizer()
        citing.citesTurns = true
        citing.onSummarize = { _ in
            MeetingSummary(overview: "Ship Friday [T1].", decisions: ["Ship Friday [T1, T9]"], actionItems: ["Write notes [T42]"])
        }
        let outcome = try await SummaryPipeline(summarizer: citing).run([(.me, "Ship Friday"), (.them, "Yes")])
        XCTAssertEqual(outcome.summary.decisions, ["Ship Friday [T1]"])
        XCTAssertEqual(outcome.summary.actionItems, ["Write notes"])
        XCTAssertEqual(outcome.summary.overview, "Ship Friday.", "The overview reads as prose: no citations")
    }

    // MARK: Reading citations

    func testCitationsAreFoundInTheirUsualForms() {
        XCTAssertEqual(SummaryCitations.turns(in: "Ship it [T3]"), [3])
        XCTAssertEqual(SummaryCitations.turns(in: "Ship it [T3, T5] and [T12]"), [3, 5, 12])
        XCTAssertEqual(SummaryCitations.turns(in: "Ship it [T3,T5]."), [3, 5])
        XCTAssertEqual(SummaryCitations.turns(in: "Ship it [T3-T5]"), [3, 4, 5])
        XCTAssertEqual(SummaryCitations.turns(in: "No [citation] here, [T] or [Tx]"), [])
    }

    func testSanitizingKeepsOnlyTurnsInRange() {
        XCTAssertEqual(SummaryCitations.keepingTurns(in: "Ship [T1, T9] now", upTo: 4), "Ship [T1] now")
        XCTAssertEqual(SummaryCitations.keepingTurns(in: "Ship now [T9].", upTo: 4), "Ship now.")
        XCTAssertEqual(SummaryCitations.keepingTurns(in: "Ship [T2-T3]", upTo: 4), "Ship [T2, T3]")
        XCTAssertEqual(SummaryCitations.removingCitations(from: "Ship now [T2] today [T3]."), "Ship now today.")
    }

    func testLinkedTurnsEachCitationIntoATurnLink() {
        XCTAssertEqual(SummaryCitations.linked("Ship it [T3, T5]."),
                       "Ship it [T3](cado-turn:3) [T5](cado-turn:5).")
        XCTAssertEqual(SummaryCitations.linked("No citations"), "No citations")
        XCTAssertEqual(SummaryCitations.linked("Already [T3](cado-turn:3)"), "Already [T3](cado-turn:3)",
                       "A link a model already wrote isn't wrapped again")
        XCTAssertEqual(SummaryCitations.turn(from: URL(string: "cado-turn:12")!), 12)
        XCTAssertNil(SummaryCitations.turn(from: URL(string: "https://example.com")!))
        XCTAssertNil(SummaryCitations.turn(from: URL(string: "cado-turn:0")!))
    }

    func testDuplicatesThatDifferOnlyByCitationAreDropped() {
        let cleaned = SummaryQualityFilter.cleaned(MeetingSummary(
            decisions: ["Ship Friday [T2]"], actionItems: ["Ship Friday [T3]"]))
        XCTAssertEqual(cleaned.actionItems, ["Ship Friday [T3]"])
        XCTAssertEqual(cleaned.decisions, [])
    }

    // MARK: Prompts

    func testCloudPromptsAskForCitationsAndOnDeviceOnesDont() {
        XCTAssertTrue(SummaryPrompts.instructions(for: .openRouter).contains("[T"))
        XCTAssertFalse(SummaryPrompts.instructions(for: .onDevice).contains("[T"))
        let merge = SummaryPrompts.mergePrompt([MeetingSummary(decisions: ["A [T1]"])], for: .openRouter)
        XCTAssertTrue(merge.contains("A [T1]"))
        XCTAssertTrue(merge.contains("citation"), "Merging keeps the citations")
    }
}
