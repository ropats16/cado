import XCTest
@testable import Cado

/// #58: the curated OpenRouter models against the summary fixtures (#64,
/// plus a Devanagari Hindi meeting) and grounded-chat checks, live. Skipped
/// unless `CADO_OPENROUTER_LIVE=1`; it spends a few cents of the owner's
/// OpenRouter credit. The key comes from a file, never the command line:
///
///     CADO_OPENROUTER_LIVE=1 CADO_OPENROUTER_KEY_FILE=/path/to/key \
///       swift test --filter OpenRouterLiveEvalTests
///
/// `CADO_OPENROUTER_MODELS=a/b,c/d` narrows the models (default: curated).
/// Prints a report; fails only when a model errors out, so prompt or model
/// changes are judged on the printed violations, citations and chat answers.
final class OpenRouterLiveEvalTests: XCTestCase {
    private var key = ""
    private var models: [String] = []

    override func setUpWithError() throws {
        let env = ProcessInfo.processInfo.environment
        guard env["CADO_OPENROUTER_LIVE"] == "1" else { throw XCTSkip("set CADO_OPENROUTER_LIVE=1 to run against OpenRouter") }
        guard let path = env["CADO_OPENROUTER_KEY_FILE"],
              let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            throw XCTSkip("set CADO_OPENROUTER_KEY_FILE to a file holding the API key")
        }
        key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        models = env["CADO_OPENROUTER_MODELS"].map { $0.split(separator: ",").map(String.init) } ?? OpenRouterModels.curated
    }

    /// Romanized Hinglish is in the #64 fixtures; this one is Devanagari.
    static let devanagari = SummaryQualityFixtures.Fixture(
        id: "hindi-devanagari",
        title: "Hindi (Devanagari) vendor call",
        turns: [
            (.me, "नमस्ते, आवाज़ आ रही है? ठीक है, शुरू करते हैं।"),
            (.them, "हाँ। पैकेजिंग वेंडर ने कीमत 18 रुपये से बढ़ाकर 22 रुपये प्रति बॉक्स कर दी है।"),
            (.me, "इतनी बढ़ोतरी नहीं चलेगी। हम दूसरे वेंडर से भी कोटेशन लेंगे और तब तक पुराना ऑर्डर नहीं बढ़ाएंगे।"),
            (.them, "ठीक है, तय हुआ कि नया ऑर्डर अभी रोकेंगे। मैं शुक्रवार तक दो और वेंडर से कोटेशन ले आऊँगा।"),
            (.me, "और मैं गुरुवार तक पिछले छह महीने का पैकेजिंग खर्च निकाल दूँगा।"),
            (.them, "एक सवाल बचा है: अगर नया वेंडर देर से डिलीवर करे तो दिवाली स्टॉक का क्या होगा? अभी पता नहीं।"),
            (.me, "हाँ, वो अभी खुला है। धन्यवाद, बाय।"),
        ],
        expectsEmpty: false, expectsMultiPart: false,
        forbiddenSubstrings: ["नमस्ते", "धन्यवाद"])

    private struct Row {
        var model: String
        var fixture: String
        var seconds: Double
        var items: Int
        var cited: Int
        var violations: [String]
        var error: String?
    }

    func testCuratedModelsOnFixturesAndChat() async throws {
        let fixtures = SummaryQualityFixtures.all + [Self.devanagari]
        let key = key
        let rows = await withTaskGroup(of: [Row].self) { group in
            for model in models {
                group.addTask {
                    var rows: [Row] = []
                    let summarizer = OpenRouterSummarizer(model: model, apiKey: key, transport: URLSessionOpenRouterTransport())
                    for fixture in fixtures {
                        let started = Date()
                        do {
                            let outcome = try await SummaryPipeline(summarizer: summarizer).run(fixture.turns)
                            let s = outcome.summary
                            let items = s.decisions + s.actionItems + s.discussion + s.openQuestions
                            var violations = SummaryQualityChecks.violations(for: outcome, fixture: fixture, provider: .openRouter)
                            let text = (items + [s.overview]).joined(separator: " ").lowercased()
                            for banned in fixture.forbiddenSubstrings where text.contains(banned.lowercased()) {
                                violations.append("kept \"\(banned)\"")
                            }
                            if text.unicodeScalars.contains(where: { (0x0900...0x097F).contains($0.value) }) {
                                violations.append("not English (Devanagari in summary)")
                            }
                            rows.append(Row(model: model, fixture: fixture.id, seconds: Date().timeIntervalSince(started),
                                            items: items.count, cited: items.filter { !SummaryCitations.turns(in: $0).isEmpty }.count,
                                            violations: violations))
                            print("=== \(model) / \(fixture.id)\n" + SummarySection.markdown(outcome, provider: .openRouter, model: model))
                        } catch {
                            rows.append(Row(model: model, fixture: fixture.id, seconds: Date().timeIntervalSince(started),
                                            items: 0, cited: 0, violations: [], error: "\(error)"))
                        }
                    }
                    rows += await Self.chatRows(model: model, key: key)
                    if model == OpenRouterModels.defaultID { rows += await Self.styleRows(model: model, key: key) }
                    return rows
                }
            }
            var all: [Row] = []
            for await rows in group { all += rows }
            return all
        }

        print("\n| Model | Fixture | s | Items | Cited | Issues |\n|---|---|---|---|---|---|")
        for row in rows.sorted(by: { ($0.model, $0.fixture) < ($1.model, $1.fixture) }) {
            let issues = row.error.map { "ERROR \($0)" } ?? (row.violations.isEmpty ? "ok" : row.violations.joined(separator: "; "))
            print("| \(row.model) | \(row.fixture) | \(String(format: "%.1f", row.seconds)) | \(row.items) | \(row.cited) | \(issues) |")
        }
        for model in models {
            let mine = rows.filter { $0.model == model }
            let issues = mine.reduce(0) { $0 + $1.violations.count + ($1.error == nil ? 0 : 1) }
            let items = mine.reduce(0) { $0 + $1.items }, cited = mine.reduce(0) { $0 + $1.cited }
            let time = mine.reduce(0) { $0 + $1.seconds }
            print("TOTAL \(model): issues \(issues), citations \(cited)/\(items), \(String(format: "%.0f", time)) s")
        }
        for row in rows where row.error != nil {
            XCTFail("\(row.model) / \(row.fixture): \(row.error!)")
        }
    }

    /// Each style on the clean and long fixtures, for the default model.
    private static func styleRows(model: String, key: String) async -> [Row] {
        var rows: [Row] = []
        for style in SummaryStyle.allCases where style != .standard {
            for fixture in [SummaryQualityFixtures.cleanShort, SummaryQualityFixtures.longMultiTopic] {
                let started = Date()
                let summarizer = OpenRouterSummarizer(model: model, apiKey: key, transport: URLSessionOpenRouterTransport(), style: style)
                do {
                    let outcome = try await SummaryPipeline(summarizer: summarizer).run(fixture.turns)
                    let s = outcome.summary
                    let items = s.decisions + s.actionItems + s.discussion + s.openQuestions
                    var violations = SummaryQualityChecks.violations(for: outcome, fixture: fixture, provider: .openRouter)
                    if style == .decisions, !s.discussion.isEmpty { violations.append("discussion in decisions style") }
                    if style == .brief, [s.decisions, s.actionItems, s.discussion, s.openQuestions].contains(where: { $0.count > 3 }) {
                        violations.append("brief list over 3")
                    }
                    print("=== \(model) / style-\(style.rawValue) / \(fixture.id)\n"
                        + SummarySection.markdown(outcome, provider: .openRouter, model: model, style: style))
                    rows.append(Row(model: model, fixture: "style-\(style.rawValue)-\(fixture.id)",
                                    seconds: Date().timeIntervalSince(started), items: items.count,
                                    cited: items.filter { !SummaryCitations.turns(in: $0).isEmpty }.count, violations: violations))
                } catch {
                    rows.append(Row(model: model, fixture: "style-\(style.rawValue)-\(fixture.id)",
                                    seconds: Date().timeIntervalSince(started), items: 0, cited: 0, violations: [], error: "\(error)"))
                }
            }
        }
        return rows
    }

    /// Grounded chat on the clean fixture: tasks split commitments from
    /// suggestions with citations; an unanswerable question isn't invented.
    private static func chatRows(model: String, key: String) async -> [Row] {
        let chat = OpenRouterChat(model: model, apiKey: key, transport: URLSessionOpenRouterTransport())
        let transcript = TranscriptChatPrompts.transcript(SummaryQualityFixtures.cleanShort.turns)
        let checks: [(id: String, question: String, check: (String) -> [String])] = [
            ("chat-tasks", TranscriptChatPrompts.recipes[0].question, { answer in
                var issues: [String] = []
                if SummaryCitations.turns(in: answer).isEmpty { issues.append("no citations") }
                let lower = answer.lowercased()
                if !lower.contains("suggest") { issues.append("no suggestions section") }
                if let range = lower.range(of: "suggest"), !lower[range.lowerBound...].contains("resize") {
                    issues.append("image resizer not filed as a suggestion")
                }
                return issues
            }),
            ("chat-unknown", "What marketing budget did they approve?", { answer in
                let plain = answer.replacingOccurrences(of: "\u{2019}", with: "'").lowercased()
                return plain.contains("doesn't say") || plain.contains("does not say") ? [] : ["invented an answer"]
            }),
            ("chat-topic", "What was said about the 15 MB upload timeout?", { answer in
                var issues: [String] = []
                if SummaryCitations.turns(in: answer).isEmpty { issues.append("no citations") }
                if !answer.contains("3%") && !answer.lowercased().contains("3 percent") { issues.append("missed the 3% figure") }
                return issues
            }),
            ("chat-hindi", "Who will write the regression tests, and by when?", { answer in
                var issues: [String] = []
                if !SummaryCitations.turns(in: answer).contains(7) { issues.append("didn't cite T7") }
                if !answer.lowercased().contains("friday") { issues.append("missed the Friday deadline") }
                if answer.unicodeScalars.contains(where: { (0x0900...0x097F).contains($0.value) }) { issues.append("not English") }
                return issues
            }),
        ]
        var rows: [Row] = []
        for (id, question, check) in checks {
            let started = Date()
            let source = id == "chat-hindi" ? TranscriptChatPrompts.transcript(SummaryQualityFixtures.mixedHindiEnglish.turns) : transcript
            do {
                let answer = try await chat.answer(question, history: [], transcript: source)
                print("=== \(model) / \(id)\nQ: \(question)\nA: \(answer)\n")
                rows.append(Row(model: model, fixture: id, seconds: Date().timeIntervalSince(started), items: 1,
                                cited: SummaryCitations.turns(in: answer).isEmpty ? 0 : 1, violations: check(answer)))
            } catch {
                rows.append(Row(model: model, fixture: id, seconds: Date().timeIntervalSince(started), items: 0, cited: 0,
                                violations: [], error: "\(error)"))
            }
        }
        return rows
    }
}
