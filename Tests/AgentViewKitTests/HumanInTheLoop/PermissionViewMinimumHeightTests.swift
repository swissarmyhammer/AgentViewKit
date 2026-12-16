@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorTestSupport
import Foundation
import Testing

/// The minimum height of a ``PermissionView`` that a host places alone, with
/// no ``RequestDeck`` around it.
///
/// The minimum probe of a host proposes a zero size. At a zero width, each
/// button of the card that has an icon shows its icon alone, in a square as
/// high as the longer side of its symbol. A wide symbol makes that square
/// higher than the button with its caption, so the card can be higher at a
/// zero width than at the width of the window. The minimum height of the
/// card must not be more than its height at the width of the window all the
/// same.
@MainActor struct PermissionViewMinimumHeightTests {
  /// The width of the window of the test, in points.
  static let windowWidth: CGFloat = 640

  /// The JSON-RPC id of the permission request of the tests.
  static let requestID = 100

  /// The params of a permission request with the options of
  /// ``ScriptedSession/permissionParams`` and the given subject.
  ///
  /// - Parameter subject: The JSON text of the subject, or `nil` for no
  ///   subject.
  /// - Returns: The JSON text of the params. The request has no description.
  static func params(subject: String?) -> String {
    let subjectMember = subject.map { #", "subject": \#($0)"# } ?? ""
    return #"""
      {"sessionId": "\#(ScriptedSession.sessionID)", "title": "Run the tool?",
       "options": [{"optionId": "yes", "name": "Allow", "kind": "allow_once"},
                   {"optionId": "no", "name": "Reject", "kind": "reject_once"}]\#(subjectMember)}
      """#
  }

  /// The command subject with a terminal.
  nonisolated static let commandSubject = #"{"type": "command", "command": "ls -la", "cwd": "/tmp", "terminalId": "terminal-1"}"#

  /// The command subject with a terminal and a long folder, which the folder
  /// chip of the card holds as its symbol alone.
  nonisolated static let longFolderSubject =
    #"{"type": "command", "command": "ls -la", "cwd": "/Users/sample/Projects/AgentViewKit/Sources/A Folder With A Very Long Name", "terminalId": "terminal-1"}"#

  /// A production change that fails this test: the card gives its height at
  /// a zero size as its minimum height, so a squeezed button row with a wide
  /// symbol makes the card higher than at the width of the window.
  @Test(arguments: [nil, Self.commandSubject, Self.longFolderSubject])
  func theMinimumHeightOfTheCardAloneIsNotMoreThanItsHeightAtTheWindowWidth(subject: String?) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let pending = try await session.receivePermissionRequest(id: Self.requestID, params: Self.params(subject: subject))

    HostedLayoutExpectations.expectMinimumHeightFitsWidth(
      of: PermissionView(request: pending, session: session.model), width: Self.windowWidth)
  }
}
