import Foundation

/// What a summary emphasises (#58), after Granola's templates. Every style
/// keeps the same five-part answer (`SummaryText`) and Summary section, so
/// notes stay readable and regenerable in any style; a style changes the
/// guidance the model gets and how much of each list is kept. Cloud only:
/// Apple Intelligence's 4K context gets the standard prompt, tuned for it.
/// Stored in the config as its raw value (`Config.summaryStyle`).
enum SummaryStyle: String, CaseIterable, Sendable {
    /// Answer-first overview, decisions, action items, discussion, open questions.
    case standard
    /// Discussion organised by topic, with more room for detail.
    case topics
    /// Only what was decided, who does what, and what's still open.
    case decisions
    /// A short read: the overview and the few points that matter most.
    case brief

    /// The style's name in Settings, the Library and the note.
    var displayName: String {
        switch self {
        case .standard: return "Standard"
        case .topics: return "Topic notes"
        case .decisions: return "Decisions & tasks"
        case .brief: return "Executive brief"
        }
    }

    /// One line for Settings and the Library's menu.
    var detail: String {
        switch self {
        case .standard: return "An overview, then decisions, action items, discussion and open questions."
        case .topics: return "Discussion grouped by topic, with the numbers and trade-offs under each."
        case .decisions: return "Only decisions, action items and open questions: no discussion."
        case .brief: return "The overview and at most three points per list."
        }
    }

    /// Added to a cloud prompt; empty for the standard style.
    var guidance: String {
        switch self {
        case .standard: return ""
        case .topics:
            return "Style: topic notes. Make Discussion the heart of the notes: one bullet per distinct topic, "
                + "\"**Topic:** what was said, with numbers, reasons and trade-offs\", in the order topics came up "
                + "(up to 8). Keep Decisions and Action items short."
        case .decisions:
            return "Style: decisions and tasks. Fill only Decisions, Action items and Open questions; write "
                + "\"- None\" under Discussion. Every action item names its owner (Me/Others) only when clear and "
                + "its deadline when stated."
        case .brief:
            return "Style: executive brief. Keep only what a busy reader must know: at most 3 bullets per list, "
                + "each one short line, and an Overview of one or two sentences."
        }
    }

    /// Items kept per list after cleanup (`SummaryQualityFilter`).
    var maxPerSection: Int {
        switch self {
        case .standard, .decisions: return 6
        case .topics: return 8
        case .brief: return 3
        }
    }

    /// Applies the style's bounds to a summary a model wrote in it.
    func bounded(_ summary: MeetingSummary) -> MeetingSummary {
        var summary = summary
        if self == .decisions { summary.discussion = [] }
        return SummaryQualityFilter.cleaned(summary, maxPerSection: maxPerSection)
    }
}

extension Config {
    /// `summaryStyle` as a style; unknown or empty reads as standard.
    var summaryStyleChoice: SummaryStyle { SummaryStyle(rawValue: summaryStyle) ?? .standard }
}
