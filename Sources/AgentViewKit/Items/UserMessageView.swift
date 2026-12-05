import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// The default view of a user message entry (plan.md §9 A2).
///
/// The view shows a ``MessageHeader``, the content blocks of the message,
/// the ``SwiftUI/EnvironmentValues/messageFooter`` slot with the entry
/// object, and the send state of the message. The send state is the status
/// symbol only, with no text, at the trailing edge of the header line, where
/// a tool call row shows its status symbol (the user, 2026-12-05). The label
/// of the status ("Sent", "Sending", "Failed") is its help tag and its
/// accessibility label. The send state is in the item scope of the message,
/// so the focus ring of the message goes around it.
///
/// The view shows a `UserMessageEntry` of a `SessionModel` (plan.md §3.2).
/// The view reads the content of the entry, so a change to the entry
/// evaluates only this view. Its identifier uses the row key of the entry,
/// which does not change when a pending message gets its `messageId`.
///
/// The view is an accessibility container with the identifier
/// `user-message-<id>` and the label "You said".
public struct UserMessageView: View, PrefixedAccessibilityIdentifier {
  /// The start of the accessibility identifier of each user message.
  public static var identifierPrefix: String { MessageRole.user.messageIdentifierPrefix }

  /// The user message entry to show.
  let entry: UserMessageEntry

  /// Makes the view of a user message entry of a session transcript.
  ///
  /// - Parameter entry: The entry to show.
  public init(entry: UserMessageEntry) {
    self.entry = entry
  }

  /// The end of the accessibility identifier of the send state of an entry.
  private static let sendStateSuffix = "-send-state"

  /// The accessibility identifier of the send state of a user message entry.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `user-message-<id>-send-state`.
  public static func sendStateIdentifier(for id: String) -> String {
    identifier(for: id) + sendStateSuffix
  }

  public var body: some View {
    TranscriptMessageView(entry: .user(entry)) {
      sendStateLabel
    }
  }

  /// The send state of the entry: pending, sent, or failed (plan.md §3.2
  /// "Prompt helper"), as a ``StatusCaption`` of its status token. The
  /// label is one accessibility element. Its label is the label of the
  /// state.
  private var sendStateLabel: some View {
    SendStateSymbol(state: entry.sendState, identifier: Self.sendStateIdentifier(for: entry.id.rowKey))
  }
}

/// The send state of a user message: the status symbol only, with no text,
/// as the status symbol of a tool call row (``ToolStatusImage``). The label
/// of the status is the help tag and the accessibility label of the symbol.
/// The real row and the flat form of a row (``TranscriptChromeLine``) show
/// it, so the two have one look.
struct SendStateSymbol: View {
  /// The send state to show.
  let state: SendState

  /// The accessibility identifier of the symbol, or an empty string for
  /// none.
  let identifier: String

  var body: some View {
    let status = EditorStatus(state)
    EditorSymbolImage(systemName: status.systemImage, tone: status.tone)
      .liveSymbolEffect(isActive: status.isLive)
      .accessibilityElement()
      .accessibilityAddTraits(.isImage)
      .accessibilityLabel(status.label)
      .accessibilityIdentifier(identifier)
      .help(status.detail ?? status.label)
  }
}

#Preview("User message") {
  if let entry = PreviewFixtures.firstEntry(in: .previewSample, as: UserMessageEntry.self) {
    UserMessageView(entry: entry)
  }
}
