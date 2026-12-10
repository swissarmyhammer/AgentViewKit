import AgentViewKitStyle
import EditorCommands
import Testing

@testable import AgentViewKit

/// Tests for the segment of the agent command scope of a connection
/// (``SwiftUI/View/agentCommandScope(connection:)``).
///
/// No test shows a window and no test waits.
struct AgentConnectionScopeTests {
  /// The id of the connection scope of the tests.
  static let connectionID = "demo-acp"

  /// A production change that fails this test: the segment of the connection
  /// scope has another kind or another id, so a card path that a host or a
  /// test makes from `agentConnection:<id>` names no scope.
  @Test func theSegmentOfAConnectionScopeIsAgentConnectionWithItsID() {
    #expect(
      AgentScopeKind.connection(Self.connectionID)
        == FocusSegment(kind: "agentConnection", id: Self.connectionID))
  }

  /// A production change that fails this test: the connection scope and the
  /// session scope have one segment kind, so a connection scope and a session
  /// scope with the same id mount the same path.
  @Test func theKindOfAConnectionScopeIsNotTheKindOfASessionScope() {
    #expect(AgentScopeKind.connection != AgentScopeKind.thread)
  }
}
