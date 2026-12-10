import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for Edit > Copy at the focused item of a thread (HIG The menu bar:
/// Copy "Duplicates the selected data"; card ^twkd2yt).
///
/// Each copy verb is a command: Copy Tool Call, Copy Request and Copy
/// Session Title. Edit > Copy (Command-C) runs the standard role `std.copy`
/// at the focus, and the role runs the copy verb of the focused item. Copy
/// Thread stays a command of its own: the role runs it only where no item
/// can copy. Each test runs a command with no key, or runs the role at the
/// path of the item, as Edit > Copy does. No test shows a window.
@MainActor struct CopyFollowsFocusTests {
  /// The objects of one test of a scripted session.
  struct Fixture {
    /// The scripted session.
    let session: ScriptedSession
    /// The fixture of the thread scope.
    let commands: AgentCommandsTests.Fixture
    /// The path of the focused item.
    let path: FocusPath
  }

  /// Makes a thread scope of a session with a tool call, with the scope of
  /// the tool call in the transcript.
  ///
  /// - Parameter pasteboard: The pasteboard of the copy verbs.
  /// - Returns: The fixture of the thread scope and the path of the tool call.
  static func toolCallFixture(pasteboard: NSPasteboard) -> (AgentCommandsTests.Fixture, FocusPath) {
    let session = SessionModel.preview(transcript: [
      .user("Why?"), .toolCall(title: "Read", kind: .read, status: .completed),
    ])
    let entry = session.transcript[1]
    let item = AgentCommandsTests.Item(segment: entry.itemScopeSegment, subject: entry)
    let fixture = AgentCommandsTests.makeFixture(session: session, items: [item]) { $0.pasteboard = pasteboard }
    return (fixture, AgentCommandsTests.itemPath(entry.itemScopeSegment, inThreadAt: fixture.path))
  }

  // MARK: - Tool call

  /// A production change that fails this test: Copy Tool Call, run from the
  /// menu with no key, does not copy the Markdown of the focused tool call.
  @Test func copyToolCallCopiesTheMarkdownOfTheToolCall() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let (fixture, path) = Self.toolCallFixture(pasteboard: pasteboard)

      #expect(fixture.system.registry.perform(AgentCommandVerb.copyToolCall.id, at: path))

      #expect(pasteboard.string(forType: .string) == "**Read**: completed (read)")
    }
  }

  /// A production change that fails this test: Copy Tool Call is available
  /// where no tool call has the focus.
  @Test func copyToolCallIsNotAvailableWithNoToolCall() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let (fixture, _) = Self.toolCallFixture(pasteboard: pasteboard)

      let availability = fixture.system.registry.availability(
        of: AgentCommandVerb.copyToolCall.id, at: fixture.path)

      #expect(availability == .unavailable(reason: "No tool call is selected."))
    }
  }

  // MARK: - Request

  /// A production change that fails this test: Edit > Copy at a permission
  /// card copies the whole thread, and not the request of the card.
  @Test func theCopyRoleAtAPermissionCardCopiesTheRequest() async throws {
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let request = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)
      let segment = AgentScopeKind.request(request.id)
      let fixture = AgentCommandsTests.makeFixture(
        session: session.model, items: [AgentCommandsTests.Item(segment: segment, subject: request)]
      ) { $0.pasteboard = pasteboard }
      fixture.system.focus(AgentCommandsTests.itemPath(segment, inThreadAt: fixture.path))

      _ = fixture.system.resolveRole(.copy)

      #expect(pasteboard.string(forType: .string) == "Edit a.swift")
    }
  }

  /// A production change that fails this test: Edit > Copy at an
  /// elicitation card copies the whole thread, and not the question of the
  /// card.
  @Test func theCopyRoleAtAnElicitationCardCopiesTheQuestion() async throws {
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let elicitation = try await session.receiveElicitation(
        id: AgentCommandFixtures.agentRequestID, params: ScriptedSession.formElicitationParams)
      let segment = AgentScopeKind.elicitation(elicitation.id)
      let fixture = AgentCommandsTests.makeFixture(
        session: session.model, items: [AgentCommandsTests.Item(segment: segment, subject: elicitation)]
      ) { $0.pasteboard = pasteboard }

      #expect(
        fixture.system.registry.perform(
          AgentCommandVerb.copyRequest.id, at: AgentCommandsTests.itemPath(segment, inThreadAt: fixture.path)))

      #expect(pasteboard.string(forType: .string) == "Your name?")
    }
  }

  // MARK: - Crumb

  /// A production change that fails this test: Edit > Copy at a crumb of
  /// the session path copies the whole thread, and not the title of the
  /// session of the crumb.
  @Test func theCopyRoleAtACrumbCopiesTheTitleOfItsSession() async throws {
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let crumb = FocusSegment.editorBreadcrumb(id: SessionCommandsTests.first.rawValue)
      let (session, fixture, _) = try await SessionCommandsTests.open(
        shown: SessionCommandsTests.grandchild, items: [AgentCommandsTests.Item(segment: crumb, subject: crumb.id)])
      defer { session.close() }
      fixture.target.pasteboard = pasteboard
      fixture.system.focus(fixture.path.appending(crumb))

      _ = fixture.system.resolveRole(.copy)

      #expect(pasteboard.string(forType: .string) == "First")
    }
  }

  /// A production change that fails this test: Copy Session Title is
  /// available at a crumb whose session is not on the shown path.
  @Test func copySessionTitleIsNotAvailableAtACrumbOfAnotherTree() async throws {
    let crumb = FocusSegment.editorBreadcrumb(id: "not-in-the-tree")
    let (session, fixture, _) = try await SessionCommandsTests.open(
      shown: SessionCommandsTests.grandchild, items: [AgentCommandsTests.Item(segment: crumb, subject: crumb.id)])
    defer { session.close() }

    let availability = fixture.system.registry.availability(
      of: AgentCommandVerb.copySessionTitle.id, at: fixture.path.appending(crumb))

    #expect(availability == .unavailable(reason: "No crumb of the session path is selected."))
  }
}
