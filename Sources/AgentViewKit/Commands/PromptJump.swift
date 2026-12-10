import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient

/// The jump of Previous Prompt and Next Prompt (``AgentCommandVerb/jumpToPrevious``,
/// ``AgentCommandVerb/jumpToNext``).
///
/// A prompt is a user message row. A prompt is a group of the transcript, so the keys of the
/// jumps are the keys of the EditorKit role previous and next group (`previousGroupKeys`,
/// `nextGroupKeys`). The `nav.previousGroup` and `nav.nextGroup` commands of EditorKit move
/// the focus, so the jumps move the focus too.
///
/// The jump starts at the focused row: the row whose item scope is on the invocation path of
/// the command. When no row is on the path, for example while the composer has the focus, the
/// jump starts at the first row in view. With no row on the path and no row in view, a forward
/// jump goes to the first prompt, and a backward jump goes nowhere.
///
/// Only a row in the transcript scope (``AgentKeyScope/transcript``) is a start row. A scope of
/// the same kind out of the transcript, such as a tool call in the detail of an activity
/// timeline, is not a row of the list, so the jump starts at the row in view.
///
/// When the jump starts at a focused row, it gives the focus to the scope of the prompt row
/// (``focusPath``), with a ``FocusMover``. When it starts at the row in view, the focus stays
/// where it is.
struct PromptJump: Equatable {
  /// The row key of the prompt row that the jump goes to.
  let rowKey: String

  /// The path of the item scope of the prompt row, which gets the focus, or `nil` when the
  /// jump did not start at a focused row.
  let focusPath: FocusPath?

  /// The jump toward `forward` from the focused row on `origin`, or from the first row of
  /// `visibleRowKeys` when no row is on `origin`.
  ///
  /// - Parameters:
  ///   - forward: `true` for the next prompt, `false` for the previous prompt.
  ///   - origin: The invocation path of the command, or `nil`.
  ///   - visibleRowKeys: The row keys of the rows in view, from the top.
  ///   - transcript: The entries of the transcript.
  /// - Returns: The jump, or `nil` when no prompt is in that direction.
  init?(
    forward: Bool, from origin: FocusPath?, visibleRowKeys: [String], in transcript: [TranscriptEntry]
  ) {
    let focused = origin.flatMap { Self.focusedRow(on: $0, in: transcript) }
    let start = focused?.position ?? visibleRowKeys.first.flatMap(transcript.position(ofRowKey:))
    guard let target = Self.promptPosition(forward: forward, from: start, in: transcript) else {
      return nil
    }
    let entry = transcript[target]
    rowKey = entry.rowKey
    focusPath = focused.map { FocusPath(Array($0.path.segments.dropLast())).appending(entry.itemScopeSegment) }
  }

  /// The focused row on `path`: the last segment of the path that is the item scope of a row
  /// of the transcript (``TranscriptEntry/itemScopeSegment``), directly in the transcript
  /// scope.
  ///
  /// A scope in a row, such as an attachment chip or a code block, is not a row, so the walk
  /// goes on to the row that holds it. A segment whose parent is not the transcript scope is
  /// not a row, so the path of the prompt row, the transcript scope and the segment of the
  /// prompt, is a path of the list.
  ///
  /// - Parameters:
  ///   - path: The invocation path of a command.
  ///   - transcript: The entries of the transcript.
  /// - Returns: The position of the entry of the row and the path of the item scope of the
  ///   row, or `nil` when no row is on the path.
  static func focusedRow(on path: FocusPath, in transcript: [TranscriptEntry]) -> (position: Int, path: FocusPath)? {
    let segments = path.segments
    for (index, segment) in segments.enumerated().reversed() where AgentScopeKind.items.contains(segment.kind) {
      guard index > 0, segments[index - 1].kind == AgentScopeKind.transcript else { continue }
      if let position = position(ofRow: segment, in: transcript) {
        return (position, FocusPath(Array(path.segments.prefix(index + 1))))
      }
    }
    return nil
  }

  /// The position of the entry whose row has the item scope `segment`.
  ///
  /// The segment of a tool call names its ACP `toolCallId`. The segment of each other row
  /// names its row key.
  ///
  /// - Parameters:
  ///   - segment: The segment of an item scope.
  ///   - transcript: The entries of the transcript.
  /// - Returns: The position, or `nil` when the segment has no id, or when no row of the
  ///   transcript has the segment.
  private static func position(ofRow segment: FocusSegment, in transcript: [TranscriptEntry]) -> Int? {
    guard let id = segment.id else { return nil }
    if segment.kind == AgentScopeKind.toolCall {
      return transcript.firstIndex { entry in
        if case .toolCall(let call) = entry { call.toolCallId.rawValue == id } else { false }
      }
    }
    guard let position = transcript.position(ofRowKey: id),
      transcript[position].itemScopeSegment == segment
    else { return nil }
    return position
  }

  /// The position of the prompt after or before `start`.
  ///
  /// - Parameters:
  ///   - forward: `true` for the next prompt, `false` for the previous prompt.
  ///   - start: The position of the row that the jump starts at, or `nil` for no row.
  ///   - transcript: The entries of the transcript.
  /// - Returns: The position of the prompt, or `nil` when there is none. With no `start`, a
  ///   forward jump gives the first prompt, and a backward jump gives `nil`.
  static func promptPosition(forward: Bool, from start: Int?, in transcript: [TranscriptEntry]) -> Int? {
    let prompts = transcript.indices.filter { position in
      if case .userMessage = transcript[position] { true } else { false }
    }
    if forward {
      return prompts.first { position in start.map { position > $0 } ?? true }
    }
    guard let start else { return nil }
    return prompts.last { $0 < start }
  }

  /// The steps that move the focus to the prompt row after a jump (``focus(_:from:)``).
  ///
  /// The live mover reads the registry of the scopes of the window (``live(geometry:window:)``).
  /// A test gives its own steps.
  struct FocusMover {
    /// Waits until the scope at a path is focusable. Gives `false` when the scope is not
    /// focusable by the timeout, or when the task is cancelled.
    let waitUntilFocusable: @MainActor (FocusPath) async -> Bool

    /// The path of the scope that holds the focus of the window now, or `nil` when the focus
    /// fell to no view.
    let focusedPath: @MainActor () -> FocusPath?

    /// Moves the focus to the scope at a path, for a cause. Tells if the focus moved.
    let moveFocus: @MainActor (FocusPath, FocusMoveCause) -> Bool

    /// The mover of the window of a thread.
    ///
    /// The wait is `GeometryRegistry.focusable(at:within:)` with the readiness timeout of
    /// EditorKit, which is long next to the layout pass that makes a lazy row. The focused
    /// path is `GeometryRegistry.focusedPath(in:)`.
    ///
    /// - Parameters:
    ///   - geometry: The registry of the scopes of the window.
    ///   - window: Gives the window of the thread, or `nil`.
    /// - Returns: The mover.
    static func live(geometry: GeometryRegistry, window: @escaping @MainActor () -> NSWindow?) -> FocusMover {
      FocusMover(
        waitUntilFocusable: { [weak geometry] path in
          await geometry?.focusable(at: path, within: GeometryRegistry.defaultReadinessTimeout) ?? false
        },
        focusedPath: { [weak geometry] in window().flatMap { geometry?.focusedPath(in: $0) } },
        moveFocus: { [weak geometry] path, cause in geometry?.requestFocus(at: path, cause: cause) ?? false })
    }

    /// Waits until the prompt row is focusable, then moves the focus to it, when the user did
    /// not move the focus in the wait.
    ///
    /// The list is lazy, so the prompt row can have no scope when the list scrolls. The wait
    /// ends when the row is focusable, at the timeout, or when a newer jump, Move Focus to Composer or
    /// Mention… cancels the task. After the wait, the focus moves only when the focused path
    /// is still `origin`, or when the focus fell to no view: the focused row can leave the
    /// lazy list in the scroll, and its view takes the focus with it. A click, a `nav.*` move
    /// or a focus of the composer in the wait gives another focused path, so the focus of the
    /// user stays.
    ///
    /// The context of a command does not tell if a key, a menu or a context menu ran it, so
    /// the move has the cause `.programmatic`.
    ///
    /// - Parameters:
    ///   - path: The path of the scope of the prompt row.
    ///   - origin: The focused path when the jump started.
    /// - Returns: `true` when the focus moved to the prompt row.
    func focus(_ path: FocusPath, from origin: FocusPath) async -> Bool {
      guard await waitUntilFocusable(path), !Task.isCancelled else { return false }
      let focused = focusedPath()
      guard focused == nil || focused == origin else { return false }
      return moveFocus(path, .programmatic)
    }
  }
}
