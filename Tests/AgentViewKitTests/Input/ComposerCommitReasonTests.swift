import EditorSwiftUI
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests of the submit rule of the composer
/// (``EditorKitPromptEditor/submitAction(for:in:)``): the action that each
/// commit of the editor calls.
///
/// Return is Commit Edit (`edit.commit`), which commits with `.submit`, and
/// calls ``PromptEditorContext/onSubmit``. Command-Return is Submit Now
/// (`edit.submitNow`), which commits with `.submitNow`, and calls
/// ``PromptEditorContext/onSendNow``. A focus loss, a cancel and a restore
/// call no action. No test shows a window.
@MainActor struct ComposerCommitReasonTests {
  /// The commit reasons that call no action. It is not isolated to the main
  /// actor, because a `@Test(arguments:)` list reads it.
  nonisolated static let silentReasons: [EditorCommitReason] = [.focusLoss, .cancel, .restore]

  /// The calls of the closures of one context.
  @MainActor final class Calls {
    /// The number of calls of ``PromptEditorContext/onSubmit``.
    var submits = 0

    /// The number of calls of ``PromptEditorContext/onSendNow``.
    var sendNows = 0

    /// A context whose submit closures count their calls.
    var context: PromptEditorContext {
      let text = Binding<AttributedString>(get: { "" }, set: { _ in })
      let submit: PromptEditorContext.Submit = { self.submits += 1 }
      let sendNow: PromptEditorContext.Submit = { self.sendNows += 1 }
      return PromptEditorContext(text: text, placeholder: "", onSubmit: submit, onSendNow: sendNow)
    }
  }

  /// A production change that fails this test: Return does not submit, or
  /// it sends at once.
  @Test func aSubmitCommitCallsOnSubmit() throws {
    let calls = Calls()

    let action = try #require(EditorKitPromptEditor.submitAction(for: .submit, in: calls.context))
    action()

    #expect(calls.submits == 1)
    #expect(calls.sendNows == 0)
  }

  /// A production change that fails this test: Command-Return does not send
  /// at once.
  @Test func aSubmitNowCommitCallsOnSendNow() throws {
    let calls = Calls()

    let action = try #require(EditorKitPromptEditor.submitAction(for: .submitNow, in: calls.context))
    action()

    #expect(calls.submits == 0)
    #expect(calls.sendNows == 1)
  }

  /// A production change that fails this test: a focus loss, Esc, or an
  /// undo of a cancel sends the prompt.
  @Test(arguments: silentReasons)
  func aFocusLossACancelAndARestoreCallNoAction(reason: EditorCommitReason) {
    let calls = Calls()

    #expect(EditorKitPromptEditor.submitAction(for: reason, in: calls.context) == nil)
  }
}
