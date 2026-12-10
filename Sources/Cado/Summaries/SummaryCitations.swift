import Foundation

/// Turn citations (#58). Cloud models see the transcript as numbered lines
/// ("[T12] Others: …", the note's turns in order, from 1) and end each
/// summary bullet or chat answer with the turns it rests on: `[T12]`,
/// `[T12, T15]` or a range `[T12-T14]`. Notes keep that plain text (it
/// reads fine in any Markdown app); the Library turns each citation into a
/// `cado-turn:` link that jumps to the turn. Pure.
enum SummaryCitations {
    static let scheme = "cado-turn"
    /// A range wider than this is read as its two ends (a model typo like
    /// "T3-T300" shouldn't light up half the meeting).
    static let maxRange = 12

    /// `[T3]`, `[T3, T5]`, `[T3,T5]`, `[T3-T5]`, `[T3–5]`.
    private static let group = try! NSRegularExpression(
        pattern: #"\[\s*T\d+(?:\s*[,;–—-]\s*T?\d+)*\s*\](?!\()"#)
    private static let token = try! NSRegularExpression(pattern: #"(T?)(\d+)|([–—-])"#)

    /// Every turn `text` cites, in order, without repeats.
    static func turns(in text: String) -> [Int] {
        var out: [Int] = []
        for numbers in groups(in: text).map(\.turns) {
            for n in numbers where !out.contains(n) { out.append(n) }
        }
        return out
    }

    /// `text` with citations of turns outside 1...`last` removed (a group
    /// with none left goes, with the space before it).
    static func keepingTurns(in text: String, upTo last: Int) -> String {
        rewrite(text) { numbers in
            let kept = numbers.filter { $0 >= 1 && $0 <= last }
            return kept.isEmpty ? nil : "[" + kept.map { "T\($0)" }.joined(separator: ", ") + "]"
        }
    }

    /// `text` with every citation removed (an overview reads as prose).
    static func removingCitations(from text: String) -> String { rewrite(text) { _ in nil } }

    /// Markdown for the Library: each cited turn a `cado-turn:N` link.
    static func linked(_ text: String) -> String {
        rewrite(text) { numbers in numbers.map { "[T\($0)](\(scheme):\($0))" }.joined(separator: " ") }
    }

    /// The turn a `cado-turn:N` link points at.
    static func turn(from url: URL) -> Int? {
        guard url.scheme == scheme else { return nil }
        let raw = url.absoluteString.dropFirst(scheme.count + 1)
        guard let n = Int(raw), n > 0 else { return nil }
        return n
    }

    /// A summary with citations to turns past `last` removed, and none in the overview.
    static func keepingTurns(in summary: MeetingSummary, upTo last: Int) -> MeetingSummary {
        var copy = summary
        let fix: (String) -> String = { keepingTurns(in: $0, upTo: last) }
        copy.decisions = summary.decisions.map(fix).filter { !$0.isEmpty }
        copy.actionItems = summary.actionItems.map(fix).filter { !$0.isEmpty }
        copy.discussion = summary.discussion.map(fix).filter { !$0.isEmpty }
        copy.openQuestions = summary.openQuestions.map(fix).filter { !$0.isEmpty }
        copy.overview = removingCitations(from: summary.overview)
        return copy
    }

    // MARK: - Reading groups

    private struct Group {
        var range: Range<String.Index>
        var turns: [Int]
    }

    private static func groups(in text: String) -> [Group] {
        let ns = NSRange(text.startIndex..., in: text)
        return group.matches(in: text, range: ns).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            return Group(range: range, turns: numbers(in: String(text[range])))
        }
    }

    /// The turns one bracket names, ranges expanded (up to `maxRange`).
    private static func numbers(in group: String) -> [Int] {
        var out: [Int] = []
        var pendingRange = false
        let ns = NSRange(group.startIndex..., in: group)
        for match in token.matches(in: group, range: ns) {
            if match.range(at: 3).location != NSNotFound { pendingRange = true; continue }
            guard let r = Range(match.range(at: 2), in: group), let n = Int(group[r]) else { continue }
            if pendingRange, let start = out.last, n > start, n - start <= maxRange {
                out += (start + 1)...n
            } else {
                out.append(n)
            }
            pendingRange = false
        }
        var seen = Set<Int>()
        return out.filter { seen.insert($0).inserted }
    }

    /// Replaces each group with `replace(turns)`; nil removes it and the
    /// whitespace before it.
    private static func rewrite(_ text: String, _ replace: ([Int]) -> String?) -> String {
        var out = ""
        var cursor = text.startIndex
        for group in groups(in: text) {
            var before = String(text[cursor..<group.range.lowerBound])
            if let replacement = replace(group.turns) {
                out += before + replacement
            } else {
                while before.last?.isWhitespace == true { before.removeLast() }
                out += before
            }
            cursor = group.range.upperBound
        }
        out += text[cursor...]
        return out
    }
}
