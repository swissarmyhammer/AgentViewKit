import FoundationModelsACPClient
import SwiftUI

/// The kind of a transcript entry: one case for each case of
/// `TranscriptEntry`.
///
/// Give a set of kinds to ``SwiftUI/View/hiddenTranscriptEntries(_:)`` to
/// hide the rows of those entries in a thread.
nonisolated public enum TranscriptEntryKind: Hashable, Sendable, CaseIterable {
  /// A `UserMessageEntry`.
  case userMessage

  /// An `AgentMessageEntry`.
  case agentMessage

  /// A `ThoughtEntry`: the reasoning of the agent.
  case thought

  /// A `ToolCallEntry`.
  case toolCall

  /// A `TerminalEntry`.
  case terminal

  /// A `PlanTranscriptEntry`.
  case plan

  /// An `UnknownEntry`.
  case unknown

  /// A `CompactionEntry`.
  case compaction

  /// An `ErrorEntry`.
  case error

  /// A `SessionMessageEntry`.
  case sessionMessage
}

extension TranscriptEntry {
  /// The kind of the entry: the kind of its case.
  nonisolated var kind: TranscriptEntryKind {
    switch self {
    case .userMessage: .userMessage
    case .agentMessage: .agentMessage
    case .thought: .thought
    case .toolCall: .toolCall
    case .terminal: .terminal
    case .plan: .plan
    case .unknown: .unknown
    case .compaction: .compaction
    case .error: .error
    case .sessionMessage: .sessionMessage
    }
  }
}

extension [TranscriptEntry] {
  /// The entries that a thread shows when it hides the entries of some
  /// kinds (``SwiftUI/View/hiddenTranscriptEntries(_:)``).
  ///
  /// This is the one filter rule of the thread. The stack of the rows, the
  /// counts of the list, the row index, the height cache, the minimap, the
  /// search and the places of the notices all read the transcript through
  /// it, so a hidden entry has no row, no tick and no hit.
  ///
  /// - Parameter kinds: The kinds of the hidden entries.
  /// - Returns: The entries whose kinds are not in `kinds`, in transcript
  ///   order. With no kind, the result is the same array.
  nonisolated func hiding(_ kinds: Set<TranscriptEntryKind>) -> [TranscriptEntry] {
    guard !kinds.isEmpty else { return self }
    return filter { !kinds.contains($0.kind) }
  }
}

extension EnvironmentValues {
  /// The kinds of the transcript entries whose rows the threads in this
  /// environment hide. The default is an empty set: each entry has a row.
  ///
  /// Set the value with ``SwiftUI/View/hiddenTranscriptEntries(_:)``.
  @Entry public var hiddenTranscriptEntries: Set<TranscriptEntryKind> = []
}

extension View {
  /// Hides the rows of the entries of `kinds` in each thread in this view.
  ///
  /// A hidden row has no element and no spacing in the stack of the rows,
  /// no tick in the minimap, no search hit and no position in the row
  /// index. The list counts only the rows that it shows. The status line of
  /// a notice after a hidden entry shows after the shown entry before it. A
  /// change of the set keeps the scroll anchor: the first row in view that
  /// the new set shows comes to the top of the view, as after a new page.
  /// A list that follows the bottom stays at the bottom.
  ///
  /// Use `.hiddenTranscriptEntries([.thought])` to show a thread with no
  /// reasoning rows.
  ///
  /// - Parameter kinds: The kinds of the entries to hide. An empty set
  ///   hides no entry.
  /// - Returns: A view whose threads hide the entries of `kinds`.
  public func hiddenTranscriptEntries(_ kinds: Set<TranscriptEntryKind>) -> some View {
    environment(\.hiddenTranscriptEntries, kinds)
  }
}
