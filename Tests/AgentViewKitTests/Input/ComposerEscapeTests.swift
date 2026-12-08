import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests of Esc in the composer: Cancel (`edit.cancel`) of the keymap, which
/// ``EditorKitPromptEditor`` binds at the scope of the composer
/// (`.cancelCommand(isActive:_:)`).
///
/// While the session has work to cancel, Esc cancels it. While it has no
/// work to cancel, Cancel does not take Esc, and Esc goes on to
/// `nav.drillOut`, which only moves the focus out. In both cases the draft
/// stays. The tests register the binding as the modifier does, in a registry
/// of three scopes: the window, the scope of the composer, and the scope of
/// the editor. No test shows a window.
@MainActor struct ComposerEscapeTests {
  /// The draft of the composer.
  static let draft: AttributedString = "Write the plan"

  /// The window, where the host registers `nav.drillOut`.
  static let window = ColumnCardScope.window

  /// The scope of the composer, where the editor binds Cancel.
  static let composerScope = ColumnCardScope.column

  /// The scope of the editor, which has the focus.
  static let editor = ColumnCardScope.card

  /// The id of `nav.drillOut` of EditorKit.
  nonisolated static let drillOutID: CommandID = "nav.drillOut"

  /// What one test records: the draft of the composer, and the runs of the
  /// cancel closure and of the drill-out.
  @MainActor final class Composer {
    /// The draft of the composer.
    var text = ComposerEscapeTests.draft

    /// The number of runs of the cancel closure of the context.
    var cancels = 0

    /// The number of runs of `nav.drillOut`.
    var drillOuts = 0

    /// The context that the composer gives to the editor.
    ///
    /// - Parameter canCancel: Whether the session has work to cancel.
    /// - Returns: The context, with a cancel closure only when `canCancel`.
    func context(canCancel: Bool) -> PromptEditorContext {
      let text = Binding<AttributedString>(get: { self.text }, set: { self.text = $0 })
      let cancel: PromptEditorContext.Submit = { self.cancels += 1 }
      return PromptEditorContext(
        text: text, placeholder: "", onSubmit: {}, onCancel: canCancel ? cancel : nil)
    }
  }

  /// A stand-in for `nav.drillOut`: it counts its runs.
  struct DrillOutStandIn: Command {
    /// The composer that records the runs.
    let composer: Composer

    var id: CommandID { ComposerEscapeTests.drillOutID }

    var title: String { "Drill Out" }

    func availability(in context: CommandContext) -> Availability { .available }

    func run(in context: CommandContext) -> Bool {
      MainActor.assumeIsolated { composer.drillOuts += 1 }
      return true
    }
  }

  /// Makes a registry with the drill-out stand-in at the window, and the
  /// Cancel binding of the editor at the scope of the composer.
  ///
  /// - Parameters:
  ///   - composer: The composer that records the runs.
  ///   - context: The context that the editor gets.
  /// - Returns: The registry.
  static func registry(_ composer: Composer, context: PromptEditorContext) -> CommandRegistry {
    var registry = ColumnCardScope.makeRegistry()
    registry.register(
      CommandDefinition(
        id: drillOutID, title: .static("Drill Out"), keys: [.cua: KeyChord.escape],
        make: { _ in DrillOutStandIn(composer: composer) }),
      at: window)
    registry.register(
      .cancel(isActive: { EditorKitPromptEditor.cancelsWork(in: context) }) {
        EditorKitPromptEditor.cancelWork(in: context)
      },
      at: composerScope)
    return registry
  }

  /// A production change that fails this test: Esc in the composer does
  /// not cancel the work of the session.
  @Test func escapeCancelsTheWorkWhenTheSessionCanCancel() {
    let composer = Composer()
    let registry = Self.registry(composer, context: composer.context(canCancel: true))

    let handled = registry.performKey(KeyChord.escape.asSequence, mode: .cua, at: Self.editor)

    #expect(handled)
    #expect(composer.cancels == 1)
    #expect(composer.drillOuts == 0)
    #expect(composer.text == Self.draft)
  }

  /// A production change that fails this test: Cancel takes Esc with no
  /// work to cancel, so Esc does not move the focus out, or Esc clears the
  /// draft.
  @Test func escapeMovesTheFocusOutAndKeepsTheDraftWhenNothingIsToCancel() {
    let composer = Composer()
    let registry = Self.registry(composer, context: composer.context(canCancel: false))

    let handled = registry.performKey(KeyChord.escape.asSequence, mode: .cua, at: Self.editor)

    #expect(handled)
    #expect(composer.cancels == 0)
    #expect(composer.drillOuts == 1)
    #expect(composer.text == Self.draft)
  }
}
