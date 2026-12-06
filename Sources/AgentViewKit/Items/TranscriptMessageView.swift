import EditorStyle
import FoundationModelsACPClient
import SwiftUI

/// The shared body of ``UserMessageView`` and ``AssistantMessageView`` for a
/// transcript entry of a `SessionModel` (plan.md §3.2).
///
/// The view shows the ACP content blocks of the entry in a
/// ``MessageLayout``, keyed by the
/// ``FoundationModelsACPClient/TranscriptEntry/ID/rowKey`` of the entry.
///
/// The view shows the content as the session model holds it in the entry,
/// through ``EntryContentView``. It keeps no copy of the content, makes no
/// kit record of it, and keeps no stream. It does not find from `agentState`
/// whether the entry streams. Each evaluation joins the text chunks. The
/// ``ResponseView`` of a text block adds only the new end of the text to its
/// EditorKit model, so a chunk changes only the model of its own block.
///
/// Below the content, the view shows the
/// ``SwiftUI/EnvironmentValues/messageFooter`` slot with the entry object,
/// when the environment has a footer.
///
/// At the trailing edge of the header line, the view shows its accessory,
/// such as the send state symbol of a user message. A tool call row shows its
/// status symbol in the same place, so the status of each row is in one
/// place (the user, 2026-12-05).
///
/// In an agent command scope, the view is in the item scope
/// `agentMessage:<rowKey>`, with the context menu of that scope (AVK-1). The
/// scope gives the `TranscriptEntry` of the message as its live subject. The
/// scope holds the whole row: the header, the content, the footer and the
/// accessory, so the focus ring of the scope goes around all of them. The
/// row has an inner padding of the tile padding (`tile.padding`) in each state, so the ring
/// stands off the text, and the text of a focused row stands where the text
/// of a row with no focus stands. The padding is part of the frame of the
/// row, so the frame of the row holds its ring, and a move that puts the row
/// below a bar also puts its ring below the bar.
///
/// The view notes ``ItemRow/contentCounterKey(for:)`` of its entry in the
/// ``BodyEvaluationCounter``, because it is the view that the content of the
/// entry evaluates again.
struct TranscriptMessageView<Accessory: View>: View {

  /// The message entry to show.
  let entry: MessageEntry

  /// The view at the trailing edge of the header line, in the item scope.
  @ViewBuilder let accessory: Accessory

  @Environment(\.messageFooter) private var footer
  @Environment(\.editorStyle) private var editorStyle

  /// Makes the view of a message entry, with an accessory at the trailing
  /// edge of its header line.
  ///
  /// - Parameters:
  ///   - entry: The message entry to show.
  ///   - accessory: The view at the trailing edge of the header line.
  init(entry: MessageEntry, @ViewBuilder accessory: () -> Accessory) {
    self.entry = entry
    self.accessory = accessory()
  }

  var body: some View {
    let key = entry.id.rowKey
    #if DEBUG
      BodyEvaluationCounter.note(ItemRow.contentCounterKey(for: key))
    #endif
    // The inset of a tile (`tile.padding`), as the thought, tool call and
    // terminal rows have, so the header line, the text and the status symbol
    // of a message stand in the columns of the other rows (the user,
    // 2026-12-05).
    let inset = editorStyle.tile.padding
    return MessageLayout(id: key, role: entry.role) {
      accessory
    } content: {
      // A code block goes out of the inset, so it has the edges of a
      // terminal tile (the user, 2026-12-06).
      EntryContentView(content: entry.content, id: key)
        .environment(\.codeBlockOutset, inset)
      if let footer {
        footer.content(entry)
      }
    }
    .padding(inset)
    .agentItemScope(AgentScopeKind.message(rowKey: key), subject: entry.transcriptEntry)
  }
}

extension TranscriptMessageView where Accessory == EmptyView {
  /// Makes the view of a message entry with no accessory.
  ///
  /// - Parameter entry: The message entry to show.
  init(entry: MessageEntry) {
    self.init(entry: entry) {}
  }
}

// MARK: - Previews

/// One message of the previews, in a narrow column that wraps its text.
private struct TranscriptMessageSample: View {
  /// The state of the message.
  let sample: PreviewFixtures.MessageSample

  var body: some View {
    if let entry = sample.entry {
      TranscriptMessageView(entry: entry)
        .frame(width: PreviewFixtures.narrowWidth)
        .padding()
    }
  }
}

#Preview("A user message") {
  TranscriptMessageSample(sample: .user)
}

#Preview("An agent message") {
  TranscriptMessageSample(sample: .agent)
}

#Preview("An agent message that streams") {
  TranscriptMessageSample(sample: .streaming)
}

#Preview("An agent message that reports an error") {
  TranscriptMessageSample(sample: .failure)
}

#Preview("A very long agent message") {
  EditorScrollView {
    TranscriptMessageSample(sample: .long)
  }
}
