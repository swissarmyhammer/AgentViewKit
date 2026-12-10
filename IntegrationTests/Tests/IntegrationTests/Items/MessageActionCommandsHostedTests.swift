import AgentViewKitDemoSupport
import AgentViewKitTestSupport
import AppKit
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

#if DEBUG
  /// Hosted tests of the buttons of the action row of a message in the
  /// footer of a thread view, where each one is the button of a command at
  /// the scope of the message (card ^y9b0k3f): Copy is Copy Message, Retry is
  /// Retry Message and Edit is Edit Message.
  @Suite(.serialized, .hostedSerially) @MainActor struct MessageActionCommandsHostedTests {
    /// The turn of ``MessageActionsHostedTests``.
    typealias Turn = MessageActionsHostedTests.SessionTurn

    /// Shows the thread of `turn`, with the action row under the messages of
    /// `role` only, so a press finds one button of each identifier.
    ///
    /// - Parameters:
    ///   - turn: The session turn.
    ///   - role: The sender of the messages that show the row.
    ///   - pasteboard: The pasteboard of Copy Message, or `nil`.
    ///   - starts: The report of the requests that the commands start, or
    ///     `nil`.
    /// - Returns: The harness.
    static func mountThread(
      _ turn: Turn, footerOf role: MessageRole, pasteboard: NSPasteboard? = nil,
      starts: ObservationReport<String>? = nil
    ) -> HostedViewHarness<some View> {
      MessageActionsHostedTests.mount(turn, pasteboard: pasteboard, requestStartReport: starts) {
        AgentThreadView(session: turn.session.model)
          .messageFooter { entry in
            if entry.role == role { MessageActions(entry: entry) }
          }
      }
    }

    @Test func retryInAThreadSendsTheEarlierUserMessage() async throws {
      let turn = try await MessageActionsHostedTests.openTurn()
      defer { turn.session.close() }
      let starts = ReportRecorder<String>()
      let harness = Self.mountThread(turn, footerOf: .assistant, starts: starts.report)
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.retry.identifier)

      #expect(starts.values == [ScriptedSession.promptMethod])
    }

    @Test func copyInAThreadCopiesTheMessage() async throws {
      let turn = try await MessageActionsHostedTests.openTurn()
      defer { turn.session.close() }
      let expected = ThreadExporter.markdown(for: turn.user.content)
      try NSPasteboard.withIsolated { pasteboard in
        let harness = Self.mountThread(turn, footerOf: .user, pasteboard: pasteboard)
        defer { harness.close() }

        try pasteboard.expectOneCopy(of: expected) {
          try harness.perform(.press, on: MessageActions.Action.copy.identifier)
        }
      }
    }
  }
#endif
