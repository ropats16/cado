import SwiftUI

/// The Chat tab (#58): ask one meeting's transcript questions. Ready-made
/// questions (recipes), the conversation with answers' turn citations
/// linked to the transcript, and the question field. Says what leaves the
/// Mac before anything is sent; explains when chat can't run here.
struct LibraryChatView: View {
    @ObservedObject var session: TranscriptChatSession
    /// The OpenRouter model answers come from, named before sending.
    let model: String?
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let reason = session.unavailableReason {
                StatusLine(text: reason, tone: .note)
            } else {
                recipes
                if !session.messages.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(session.messages) { message in
                            ChatMessageView(message: message)
                        }
                    }
                }
                if session.isAnswering {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("Answering…").font(Brand.Typography.caption).foregroundStyle(Brand.Palette.inkSecondary)
                    }
                }
                if let problem = session.problem, !session.isAnswering {
                    StatusLine(text: problem, tone: .problem)
                }
                field
                footer
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.Palette.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Brand.Palette.outline(contrast)))
    }

    private var recipes: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ASK ABOUT THIS MEETING")
                .font(.system(size: 10.5, weight: .semibold)).tracking(0.63)
                .foregroundStyle(Brand.Palette.inkTertiary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
                ForEach(TranscriptChatPrompts.recipes, id: \.title) { recipe in
                    Button(recipe.title) { Task { await session.ask(recipe.question) } }
                        .buttonStyle(SettingsActionStyle())
                        .disabled(!session.canAsk)
                        .help(recipe.question)
                }
            }
        }
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Ask a question about this meeting", text: $session.draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .focused($fieldFocused)
                .onSubmit { Task { await session.ask() } }
                .disabled(session.isAnswering)
            Button("Ask") { Task { await session.ask() } }
                .buttonStyle(SettingsActionStyle())
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!session.canAsk || session.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Sends this note's transcript and your question to OpenRouter (\(OpenRouterModels.effective(model ?? ""))). "
                 + "Answers come only from the transcript and aren't saved.")
                .font(Brand.Typography.caption).foregroundStyle(Brand.Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if !session.messages.isEmpty {
                Button("Copy") { SystemClipboard().write(session.conversationText) }
                    .buttonStyle(.plain).font(Brand.Typography.caption).foregroundStyle(Brand.Palette.accentText)
                Button("Clear") { session.clear() }
                    .buttonStyle(.plain).font(Brand.Typography.caption).foregroundStyle(Brand.Palette.accentText)
                    .disabled(session.isAnswering)
            }
        }
    }
}

/// A question (right, on a tinted surface) or an answer (Markdown, with
/// turn citations as links to the transcript).
private struct ChatMessageView: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .user:
            HStack {
                Spacer(minLength: 60)
                Text(message.text).font(.system(size: 13)).foregroundStyle(Brand.Palette.ink)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Brand.Palette.selection, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .accessibilityLabel("You asked: \(message.text)")
        case .assistant:
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(MarkdownBlock.parse(SummaryCitations.linked(message.text)).enumerated()), id: \.offset) { _, block in
                    MarkdownBlockView(block: block)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
