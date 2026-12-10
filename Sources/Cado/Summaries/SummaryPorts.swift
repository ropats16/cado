import Foundation

// The seam between meeting summaries (#34) and whatever writes them: an
// on-device model today (`OnDeviceSummarizer`, Apple Foundation Models),
// others later (#35) behind the same port. Everything above the port
// (chunking, merging, the note's Summary section, when to run) is pure or
// app-side and doesn't know which provider runs.

/// What a summary says (#64). Pure.
struct MeetingSummary: Equatable, Sendable {
    var overview: String = ""
    var decisions: [String] = []
    var actionItems: [String] = []
    var discussion: [String] = []
    var openQuestions: [String] = []

    /// An overview with no items is not a summary (#64).
    var isEmpty: Bool { decisions.isEmpty && actionItems.isEmpty && discussion.isEmpty && openQuestions.isEmpty }

    /// A summary with no items has no overview; one with items has its overview
    /// as plain prose of at most two sentences (`SummaryText.clippedOverview`) (#64).
    func normalized() -> MeetingSummary {
        var copy = self
        copy.overview = isEmpty ? "" : SummaryText.clippedOverview(overview)
        return copy
    }
}

/// How much text one call may take, in estimated tokens (`TokenEstimate`).
/// The pipeline splits the transcript and the merge steps to fit.
struct SummarizerLimits: Equatable, Sendable {
    /// Transcript text per `summarize` call.
    var passageTokens: Int
    /// Partial summaries (as `SummaryText`) per `merge` call.
    var mergeTokens: Int
}

/// Why a provider can't summarize at all right now. Each has a plain
/// sentence for Settings and the Library (`explanation`).
enum SummarizerUnavailable: Equatable, Sendable {
    /// Before macOS 26 (no Foundation Models).
    case needsNewerMacOS
    /// This Mac can't run Apple Intelligence.
    case deviceNotEligible
    /// Apple Intelligence is switched off in System Settings.
    case appleIntelligenceOff
    /// The model is still downloading or getting ready.
    case modelNotReady
    /// The provider needs setting up first (e.g. an API key, #35); the
    /// sentence says what.
    case notSetUp(String)
    /// Unavailable for a reason the system didn't name (one newer than
    /// this build knows).
    case unknown

    var explanation: String {
        switch self {
        case .needsNewerMacOS: return "Meeting summaries need macOS 26 or later with Apple Intelligence."
        case .deviceNotEligible: return "This Mac can't run Apple Intelligence, so it can't summarize meetings."
        case .appleIntelligenceOff:
            return "Turn on Apple Intelligence in System Settings › Apple Intelligence & Siri to summarize meetings."
        case .modelNotReady:
            return "Apple Intelligence is still getting ready on this Mac. New meetings are summarized once it's "
                + "ready; older notes can be summarized from the Library."
        case .notSetUp(let sentence): return sentence
        case .unknown: return "Apple Intelligence isn't available on this Mac right now, so meetings can't be summarized."
        }
    }
}

enum SummarizerAvailability: Equatable, Sendable {
    case available
    case unavailable(SummarizerUnavailable)

    var isAvailable: Bool { self == .available }
}

/// What a single call can fail with. Adapters map their own errors to these;
/// `SummaryPipeline` decides per case whether a passage is left out, the
/// call retried, or the whole run stopped (so the note keeps its old summary).
enum SummarizerError: Error, Equatable, Sendable {
    /// The provider can't run at all. Stops the run.
    case unavailable(SummarizerUnavailable)
    /// Try again shortly (rate-limited, e.g. Foundation Models while the app
    /// is in the background, or another request running). Retried with
    /// backoff; stops the run if it doesn't clear.
    case busy
    /// The input was over the provider's limit after all (the estimate was
    /// low): the pipeline splits it and tries the halves; left out after
    /// `SummaryPipeline.maxSplits`.
    case tooLong
    /// The model declined this passage (a refusal or a safety filter, or an
    /// answer with none of the asked-for lists). Left out; other passages
    /// may still work.
    case refused
    /// It can't handle this language. Left out.
    case unsupportedLanguage
    /// A merge answer missed one of the lists (cut off at the answer limit,
    /// or the model dropped it): the pipeline joins the parts itself.
    case incomplete
    /// Anything else, described for the log. Stops the run.
    case failed(String)
}

/// Writes summaries. One implementation per provider (`SummaryProvider`).
/// Calls may come from any thread, one at a time per summarizer.
protocol MeetingSummarizer: Sendable {
    var limits: SummarizerLimits { get }
    /// Summarizes one passage of a meeting: `transcript` is turns as
    /// "Me: …" / "Others: …" lines; `part`/`of` say where it sits
    /// (1-based; `of` is 1 for a whole meeting).
    func summarize(_ transcript: String, part: Int, of: Int) async throws -> MeetingSummary
    /// Combines partial summaries of consecutive passages of one meeting,
    /// in order, into one.
    func merge(_ parts: [MeetingSummary]) async throws -> MeetingSummary
    /// Writes a 1-2 sentence overview for an already-extracted summary when
    /// the main pass or merge did not produce one (e.g. only one part of a
    /// multi-part meeting survived, a merge omitted Overview, or a failed
    /// merge fell back to joining parts). Empty when unavailable.
    func overview(for summary: MeetingSummary) async throws -> String
    /// The model that writes, named in the note's attribution (cloud
    /// providers); nil for the on-device one.
    var attributionModel: String? { get }
    /// Whether it reads numbered turns ("[T3] Me: …") and cites them (#58).
    /// The on-device model doesn't: its 4K context is better spent on words.
    var citesTurns: Bool { get }
}

extension MeetingSummarizer {
    var attributionModel: String? { nil }
    var citesTurns: Bool { false }
    func overview(for summary: MeetingSummary) async throws -> String { "" }
}

/// Who writes summaries. Stored in the config as its raw value
/// (`Config.summaryProvider`); #35 adds a cloud one.
enum SummaryProvider: String, CaseIterable, Sendable {
    /// Apple Foundation Models on this Mac (macOS 26, Apple Intelligence).
    case onDevice = "on-device"
    /// OpenRouter's cloud models (#35). Opt-in: the meeting's text leaves
    /// the Mac, so it also needs the user's consent and an API key.
    case openRouter = "openrouter"

    private static let caveat = "It can miss or get things wrong; the transcript below is what was said."

    /// The italic line under a summary in the note; `model` names the model
    /// that wrote it for providers with a choice.
    func attribution(model: String?) -> String {
        switch self {
        case .onDevice: return "Summarized on this Mac by Apple Intelligence. \(Self.caveat)"
        case .openRouter:
            let name = model.flatMap { $0.isEmpty ? nil : $0 } ?? OpenRouterModels.defaultID
            return "Summarized by \(name) through OpenRouter; the meeting's text was sent off this Mac to do it. \(Self.caveat)"
        }
    }

    var attribution: String { attribution(model: nil) }
}

/// Which providers can run here, and the summarizer for one. The live one
/// is `LiveSummarizerCatalog`; fake in tests.
protocol SummarizerCatalog {
    func availability(of provider: SummaryProvider) -> SummarizerAvailability
    /// nil when `availability(of:)` isn't `.available`.
    func summarizer(for provider: SummaryProvider) -> MeetingSummarizer?
    /// The same, writing in `style` (#58) where the provider has styles.
    func summarizer(for provider: SummaryProvider, style: SummaryStyle) -> MeetingSummarizer?
}

extension SummarizerCatalog {
    func summarizer(for provider: SummaryProvider, style: SummaryStyle) -> MeetingSummarizer? { summarizer(for: provider) }
}

/// The real providers.
struct LiveSummarizerCatalog: SummarizerCatalog {
    func availability(of provider: SummaryProvider) -> SummarizerAvailability {
        switch provider {
        case .onDevice: return OnDeviceSummarizer.availability
        // Needs the config, the consent and the key: `ConfiguredSummarizerCatalog`.
        case .openRouter: return .unavailable(.notSetUp(OpenRouterSetup.notSetUpSentence))
        }
    }

    func summarizer(for provider: SummaryProvider) -> MeetingSummarizer? {
        guard availability(of: provider).isAvailable else { return nil }
        switch provider {
        case .onDevice: return OnDeviceSummarizer.make()
        case .openRouter: return nil
        }
    }
}
