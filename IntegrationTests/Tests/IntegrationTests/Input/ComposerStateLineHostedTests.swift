#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import EditorTestSupport
  import FoundationModelsACP
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// The state of the agent is one line in the accessory row of the
  /// composer, between the status bar items (the context gauge) and the
  /// buttons at the end of the row, and each item of that row has one height
  /// and one vertical center.
  ///
  /// The user (2026-12-04): "this is a poor use of space -- we have plenty of
  /// room for one line status messages between the context 'ring' and the
  /// send button that is dead space. stacking two glass tile full width
  /// status-es is wasteful of vertical space." And: "be smart about the
  /// height -- so all the row below the compose needs items of consistent
  /// height".
  ///
  /// Each test mounts an ``AgentThreadView`` in a window that the harness
  /// shows, and reads the accessibility frames after one render pass.
  @Suite(.serialized, .hostedSerially) @MainActor struct ComposerStateLineHostedTests {
    /// The size of the window.
    static let size = CGSize(width: 560, height: 420)

    /// The largest difference, in points, between two edges or two heights
    /// that a test counts as the same: one pixel of a 1x screen. On a 1x
    /// screen (the CI runner) an accessibility frame snaps out to whole
    /// pixels, so a 22 pt item at a half-point origin reads as 23 pt high.
    static let tolerance: CGFloat = 1

    /// The usage update that gives the context gauge a value.
    static let usage = PreviewTranscriptItem.update(.usageUpdate(UsageUpdate(size: 200_000, used: 90_000)))

    /// A session whose agent ended its turn.
    static var idleSession: SessionModel {
      .preview(transcript: [
        .agent("Done."), usage, .update(.stateUpdate(.idle(IdleStateUpdate(stopReason: .endTurn)))),
      ])
    }

    /// A session whose agent runs.
    static var runningSession: SessionModel {
      .preview(transcript: [.agent("Working."), usage, .update(.stateUpdate(.running(RunningStateUpdate())))])
    }

    /// A session whose agent stopped for a stop reason with a long title.
    static var longMessageSession: SessionModel {
      .preview(transcript: [
        .agent("Done."), usage,
        .update(.stateUpdate(.idle(IdleStateUpdate(stopReason: .unknown("_a_very_long_reason"))))),
      ])
    }

    /// The identifiers of the items of the accessory row that the thread of
    /// a session can show, in their order.
    static let rowItemIdentifiers = [
      PermissionModePicker.pickerIdentifier,
      StatusBarItems.identifier(for: .context),
      StateBanner.bannerIdentifier,
      SpeechInputButton.identifier,
      DefaultPromptAccessory.stopIdentifier,
      DefaultPromptAccessory.submitIdentifier,
    ]

    /// Mounts the thread of a session.
    ///
    /// - Parameters:
    ///   - session: The session.
    ///   - width: The width of the window.
    /// - Returns: The harness, after one render pass.
    static func mount(_ session: SessionModel, width: CGFloat = size.width) -> HostedViewHarness<some View> {
      let harness = HostedViewHarness(size: CGSize(width: width, height: size.height)) {
        AgentThreadView(session: session).barInsets()
      }
      harness.render()
      return harness
    }

    /// The frames of the items of the accessory row that the harness shows,
    /// by identifier.
    ///
    /// - Parameter harness: The harness.
    /// - Returns: The frames.
    static func rowFrames(in harness: HostedViewHarness<some View>) -> [(String, CGRect)] {
      rowItemIdentifiers.compactMap { id in harness.frame(identifier: id).map { (id, $0) } }
    }

    /// A production change that fails this test: the state shows as a bar
    /// above the composer, or not between the gauge and the send button.
    @Test(arguments: [false, true])
    func theStateIsOneLineInTheRowBetweenTheGaugeAndTheSendButton(running: Bool) throws {
      let harness = Self.mount(running ? Self.runningSession : Self.idleSession)
      defer { harness.close() }

      let state = try #require(harness.frame(identifier: StateBanner.bannerIdentifier))
      let gauge = try #require(harness.frame(identifier: StatusBarItems.identifier(for: .context)))
      let send = try #require(harness.frame(identifier: DefaultPromptAccessory.submitIdentifier))
      #expect(abs(state.midY - send.midY) <= Self.tolerance, "state \(state), send \(send)")
      #expect(abs(state.height - DefaultPromptAccessory.rowItemHeight) <= Self.tolerance, "state \(state)")
      #expect(state.minX >= gauge.maxX, "state \(state), gauge \(gauge)")
      #expect(state.maxX <= send.minX, "state \(state), send \(send)")
    }

    /// A production change that fails this test: a long state message wraps
    /// to a second line, or pushes the send button out of its place.
    @Test func aLongMessageIsOneTruncatedLineAndTheSendButtonKeepsItsPlace() throws {
      let width: CGFloat = 360
      let short = Self.mount(Self.idleSession, width: width)
      let shortSend = try #require(short.frame(identifier: DefaultPromptAccessory.submitIdentifier))
      short.close()
      let long = Self.mount(Self.longMessageSession, width: width)
      defer { long.close() }

      let state = try #require(long.frame(identifier: StateBanner.bannerIdentifier))
      let send = try #require(long.frame(identifier: DefaultPromptAccessory.submitIdentifier))
      #expect(abs(state.height - DefaultPromptAccessory.rowItemHeight) <= Self.tolerance, "state \(state)")
      #expect(abs(send.minX - shortSend.minX) <= Self.tolerance, "send \(send), before \(shortSend)")
      #expect(abs(send.midY - shortSend.midY) <= Self.tolerance, "send \(send), before \(shortSend)")
      #expect(state.maxX <= send.minX, "state \(state), send \(send)")
    }

    /// A production change that fails this test: an item of the row has a
    /// height or a vertical center of its own.
    @Test(arguments: ["idle", "running", "pending"])
    func eachItemOfTheRowHasOneHeightAndOneCenter(state: String) throws {
      let session =
        switch state {
        case "idle": Self.idleSession
        case "running": Self.runningSession
        default:
          CancelFixtures.makeSession(
            state: .idle(IdleStateUpdate(stopReason: .endTurn)), pendingPermissions: [CancelFixtures.permissionRequest])
        }
      let harness = Self.mount(session)
      defer { harness.close() }

      let frames = Self.rowFrames(in: harness)
      let ids = frames.map(\.0)
      #expect(ids.contains(StateBanner.bannerIdentifier), "\(ids)")
      #expect(ids.contains(DefaultPromptAccessory.submitIdentifier), "\(ids)")
      let center = try #require(frames.last).1.midY
      for (id, frame) in frames {
        #expect(abs(frame.height - DefaultPromptAccessory.rowItemHeight) <= Self.tolerance, "\(id) \(frame)")
        #expect(abs(frame.midY - center) <= Self.tolerance, "\(id) \(frame), center \(center)")
      }
    }
  }
#endif
