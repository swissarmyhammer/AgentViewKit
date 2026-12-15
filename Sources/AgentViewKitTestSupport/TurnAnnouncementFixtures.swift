import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// The scripted sessions of the turn announcement tests, and the collection
/// of their announcements.
///
/// The turn announcement tests and the hosted tests of the order of the work
/// of the agent share these helpers.
public enum TurnAnnouncementFixtures {
  /// Opens a scripted session whose agent answers each prompt in the
  /// ACPAgent order.
  ///
  /// - Parameter turns: The `session/update` values that the agent sends
  ///   after the echo of each prompt, one list for each prompt, in prompt
  ///   order. A prompt with no list gets no update.
  /// - Returns: The scripted session.
  /// - Throws: The error of the JSON parser, or of the open.
  public static func open(turns: [[String]]) async throws -> ScriptedSession {
    let frames = try turns.map { turn in
      try turn.map { ScriptedSession.sessionUpdateFrame(update: try JSONValue(json: $0)) }
    }
    return try await ScriptedSession.open {
      $0.promptEchoOrder = .afterResult
      $0.followUps[ScriptedSession.promptMethod] = { _, count in
        frames.indices.contains(count - 1) ? frames[count - 1] : []
      }
    }
  }

  /// The announcements that a reader took from the stream, and whether the
  /// stream has ended.
  private struct Collected: Sendable {
    /// The announcements, in order.
    var texts: [String] = []

    /// Whether the stream ended.
    var isEnded = false
  }

  /// Waits until the model of `session` has `last` as its agent state, then
  /// disconnects, and gives each announcement of `announcements`.
  ///
  /// The disconnect ends the stream. The wait for the end has a bound, so a
  /// stream that does not end fails the test and does not hang it. The bound
  /// is a guard against a defect, not a time limit on the end: when the
  /// process stalls for longer than the bound, the timer and the reader
  /// resume together, and the timer can win. So at the bound the wait reads
  /// the state of the reader once more, and a stream that did end passes. Only
  /// a stream that has not ended after the bound is a fault.
  ///
  /// - Parameters:
  ///   - announcements: The announcement stream of the session model.
  ///   - session: The scripted session.
  ///   - last: The last agent state that the agent sends.
  /// - Returns: The announcements, in order.
  /// - Throws: ``BoundedTaskError/noEnd(_:)`` when the stream has not ended
  ///   at the bound.
  public static func collect(
    _ announcements: AsyncStream<String>, of session: ScriptedSession, endingWith last: StateUpdate
  ) async throws -> [String] {
    await ObservationWait.until(within: BoundedWait.defaultBound) {
      session.model.agentState == last
    }
    try? await session.connection.disconnect()
    let collected = WaitableState(Collected())
    let reader = Task {
      // An async sequence has no `map` into an array, so the loop collects it.
      for await text in announcements {
        collected.update { $0.texts.append(text) }
      }
      collected.update { $0.isEnded = true }
    }
    let outcome = await collected.waitOutcome { $0.isEnded }
    guard collected.read({ $0.isEnded }) else {
      outcome.record()
      reader.cancel()
      throw BoundedTaskError.noEnd(BoundedWait.defaultBound)
    }
    return collected.read { $0.texts }
  }
}
