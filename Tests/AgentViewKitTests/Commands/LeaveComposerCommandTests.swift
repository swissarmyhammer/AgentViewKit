@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// Tests for Leave Composer (``AgentCommandVerb/leaveComposer``), run with no
/// key (D137 (d)).
///
/// The composer is a hook that counts its leaves. The first responder of
/// the window is a seam of the target, so a test gives an editable text
/// view, or no text input, with no window. No test waits.
@MainActor struct LeaveComposerCommandTests {
  /// Makes a thread scope whose composer counts its leaves. An editable
  /// text view is the first responder of the window: the editor of the
  /// composer when `editing` is `true`, else a field of another view, such
  /// as a request card.
  ///
  /// - Parameters:
  ///   - editing: Whether the editor of the composer has the focus.
  ///   - leaves: The count of the leaves of the composer.
  /// - Returns: The fixture.
  static func makeFixture(editing: Bool, leaves: CallCounter = CallCounter()) -> AgentCommandsTests.Fixture {
    let model = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    let textView = NSTextView()
    return AgentCommandsTests.makeFixture(session: model) { target in
      target.firstResponder = { textView }
      target.composer = AgentComposerHook(
        owner: ObjectIdentifier(target), canSubmit: { false }, submit: { nil }, load: { _ in },
        focus: { true }, isEditing: { editing },
        leave: {
          leaves.count += 1
          return true
        })
    }
  }

  @Test func leaveComposerLeavesTheEditorWhileItHasTheFocus() {
    let leaves = CallCounter()
    let fixture = Self.makeFixture(editing: true, leaves: leaves)

    #expect(fixture.system.perform(AgentCommandVerb.leaveComposer.id))
    #expect(leaves.count == 1)
  }

  /// A field of a request card has the focus, not the editor of the
  /// composer: Leave Composer is not available, and the field keeps the
  /// focus.
  ///
  /// A production change that fails this test: Leave Composer reads any
  /// text input that has the focus.
  @Test func leaveComposerIsNotAvailableWhileAnotherTextInputHasTheFocus() throws {
    let fixture = Self.makeFixture(editing: false)

    #expect(try !AgentCommandsTests.isAvailable(.leaveComposer, in: fixture))
  }

  @Test func leaveComposerDoesNotLeaveWhileAnotherTextInputHasTheFocus() {
    let leaves = CallCounter()
    let fixture = Self.makeFixture(editing: false, leaves: leaves)

    #expect(!fixture.system.perform(AgentCommandVerb.leaveComposer.id))
    #expect(leaves.count == 0)
  }

  @Test func theTitleOfLeaveComposerIsLeaveComposer() {
    #expect(AgentCommandVerb.leaveComposer.title == "Leave Composer")
  }
}
