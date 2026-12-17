#if DEBUG
  import AgentViewKitTestSupport
  import AppKit
  import EditorCommands
  import EditorCommandsUI
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  @testable import AgentViewKit

  /// The hidden Scroll to Bottom pill draws nothing over a thread that is
  /// pinned to the bottom (task ^ctzmqh3).
  ///
  /// The tests read the frame of the control scope of the pill in the thread:
  /// the hidden pill has a scale of zero, so its frame has no area, and the
  /// shown pill has the frame of its button. The thread is in a borderless
  /// window that is never ordered in, as in ``AnswerTextHitTests``: no window
  /// shows, and no window takes the focus.
  @MainActor @Suite struct ConversationPillDrawTests {
    /// A session with a short transcript: one prompt and one answer.
    ///
    /// - Returns: The session model.
    static func shortSession() -> SessionModel {
      .preview(transcript: [.user("Read the file."), .agent(AnswerTextHitTests.answer)])
    }

    /// A thread of `session` with the default composer, `anchors` and
    /// `system`, laid out one time in a window that is never ordered in
    /// (``AnswerTextHitTests/mount(_:)``).
    ///
    /// - Parameters:
    ///   - session: The session model of the thread.
    ///   - anchors: The manager of the scroll position of the thread.
    ///   - system: The command system of the thread.
    /// - Returns: The host of the thread: the content view of the window.
    static func mountThread(_ session: SessionModel, anchors: ScrollAnchorManager, system: CommandSystem)
      throws -> NSView
    {
      let window = AnswerTextHitTests.mount(
        AgentThreadView(session: session, anchors: anchors) { DefaultThreadComposer() }.commandSystem(system))
      return try #require(window.contentView)
    }

    /// The frame of the control scope of the pill in the window of a thread
    /// (top left, y down), or `nil` when the pill has no live control scope.
    ///
    /// The hidden pill has a scale of zero around its center, so its control
    /// scope has no area. The shown pill has the area of its button.
    ///
    /// - Parameter system: The command system of the thread.
    /// - Returns: The frame.
    static func pillFrame(in system: CommandSystem) -> CGRect? {
      let segment = AgentScopeKind.control(ScrollToBottomPill.identifier)
      return system.geometry.livePaths.first { $0.segments.last == segment }
        .flatMap(system.geometry.rect(of:))
    }

    /// A production change that fails this test: the pill hides its
    /// button with an opacity or a scale inside the glass container of the
    /// floating controls. The container draws the label of a glass button
    /// itself, and it does not apply the opacity or the scale of the views
    /// between it and the button. Thus the gray label "Scroll to Bottom" of
    /// the disabled button showed above the composer of each short thread.
    @Test func aPinnedPillDrawsNothingAboveTheComposer() throws {
      let system = CommandSystem()
      let anchors = ScrollAnchorManager()
      let hosting = try Self.mountThread(Self.shortSession(), anchors: anchors, system: system)
      try #require(anchors.isPinnedToBottom)

      let frame = try #require(Self.pillFrame(in: system), "\(system.geometry.livePaths)")

      #expect(frame.isEmpty)
    }

    /// A production change that fails this test: the pill hides its button
    /// also while the list is not pinned, such as with a glass container
    /// that draws no label. The test also shows that the frame that the
    /// other test reads is the frame of the shown button.
    @Test func anUnpinnedPillDrawsItsLabel() throws {
      let system = CommandSystem()
      let anchors = ScrollAnchorManager()
      let session = Self.shortSession()
      let hosting = try Self.mountThread(session, anchors: anchors, system: system)
      ConversationPillMountTests.unpin(anchors, rowKeys: session.transcript.map(\.rowKey))
      hosting.layoutSubtreeIfNeeded()
      try #require(!anchors.isPinnedToBottom)

      let frame = try #require(Self.pillFrame(in: system), "\(system.geometry.livePaths)")

      #expect(!frame.isEmpty)
    }
  }
#endif
