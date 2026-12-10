import Foundation
@testable import Cado

/// A `MeetingSummarizer` that answers from closures and records each call.
/// Its default summary of a passage is one discussion item per line ("Me: hi" →
/// "hi"), and a merge is `MeetingSummary.combined`, so outcomes are easy
/// to predict.
final class FakeSummarizer: MeetingSummarizer, @unchecked Sendable {
    enum Call: Equatable {
        case summarize(String, part: Int, of: Int)
        case merge(Int)
        case overview
    }

    let limits: SummarizerLimits
    private let lock = NSLock()
    private var _calls: [Call] = []
    var onSummarize: (String) throws -> MeetingSummary = FakeSummarizer.echo
    var onMerge: ([MeetingSummary]) throws -> MeetingSummary = { .combined($0) }
    var onOverview: ((MeetingSummary) throws -> String)? = nil
    var citesTurns = false

    var calls: [Call] { lock.withLock { _calls } }
    var passages: [String] {
        calls.compactMap { if case .summarize(let text, _, _) = $0 { return text } else { return nil } }
    }

    init(limits: SummarizerLimits = SummarizerLimits(passageTokens: 2_000, mergeTokens: 2_000)) {
        self.limits = limits
    }

    static func echo(_ passage: String) -> MeetingSummary {
        MeetingSummary(discussion: passage.components(separatedBy: "\n").map {
            $0.split(separator: ":", maxSplits: 1).last.map { $0.trimmingCharacters(in: .whitespaces) } ?? $0
        })
    }

    func summarize(_ transcript: String, part: Int, of: Int) async throws -> MeetingSummary {
        lock.withLock { _calls.append(.summarize(transcript, part: part, of: of)) }
        return try onSummarize(transcript)
    }

    func merge(_ parts: [MeetingSummary]) async throws -> MeetingSummary {
        lock.withLock { _calls.append(.merge(parts.count)) }
        return try onMerge(parts)
    }

    func overview(for summary: MeetingSummary) async throws -> String {
        guard let onOverview else { return "" }
        lock.withLock { _calls.append(.overview) }
        return try onOverview(summary)
    }
}

/// A catalog with one fixed availability and summarizer.
final class FakeSummarizerCatalog: SummarizerCatalog {
    var availability: SummarizerAvailability
    let summarizer: FakeSummarizer

    init(_ availability: SummarizerAvailability = .available, summarizer: FakeSummarizer = FakeSummarizer()) {
        self.availability = availability
        self.summarizer = summarizer
    }

    /// The style each summarizer was asked for (#58).
    private(set) var styles: [SummaryStyle] = []

    func availability(of provider: SummaryProvider) -> SummarizerAvailability { availability }
    func summarizer(for provider: SummaryProvider) -> MeetingSummarizer? {
        availability.isAvailable ? summarizer : nil
    }
    func summarizer(for provider: SummaryProvider, style: SummaryStyle) -> MeetingSummarizer? {
        styles.append(style)
        return summarizer(for: provider)
    }
}

/// A `SummaryPipeline.sleep` that returns at once and records each wait.
final class SleepRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _waits: [Duration] = []
    var waits: [Duration] { lock.withLock { _waits } }

    var sleep: @Sendable (Duration) async throws -> Void {
        { [self] wait in lock.withLock { _waits.append(wait) } }
    }
}
