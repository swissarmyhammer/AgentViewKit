@testable import AgentViewKitStyle
import EditorSwiftUI
import Testing

/// Checks the Dismiss action of a dismissible ``StatusBar``.
@Suite @MainActor struct StatusBarDismissTests {
  @Test func theDismissActionHasTheDismissSymbol() {
    let action = StatusBar.Action.makeDismiss(identifier: "dismiss", perform: {})

    #expect(action.systemImage == EditorSymbol.action(.dismiss).systemImage)
  }

  @Test func theDismissActionHasItsIdentifier() {
    let action = StatusBar.Action.makeDismiss(identifier: "dismiss", perform: {})

    #expect(action.identifier == "dismiss")
  }

  @Test func theDismissActionTakesAPress() {
    let action = StatusBar.Action.makeDismiss(identifier: "dismiss", perform: {})

    #expect(action.isEnabled)
  }

  @Test func theDismissActionShowsOnlyItsSymbol() {
    let action = StatusBar.Action.makeDismiss(identifier: "dismiss", perform: {})

    #expect(action.isIconOnly)
  }

  @Test func anActionShowsItsTitleByDefault() {
    let action = StatusBar.Action(
      title: "Retry", systemImage: EditorSymbol.action(.reload).systemImage, identifier: "retry", isEnabled: true,
      perform: {})

    #expect(!action.isIconOnly)
  }

  @Test func theDismissActionRunsItsClosure() {
    var pressed = false
    let action = StatusBar.Action.makeDismiss(identifier: "dismiss") { pressed = true }

    action.perform?()

    #expect(pressed)
  }
}

/// Checks a ``StatusBar`` with a button of the host and a Dismiss button
/// (KanbanViewKit ^k97m1gh), and the bar with one button, which stays as it
/// was.
@Suite @MainActor struct StatusBarTwoActionTests {
  /// The text of the bars of the tests.
  static let message = StatusBar.Message(
    title: "The rules cannot run", explanation: "No model is set for the rule checks.",
    symbolName: EditorSymbol.severity(.error).systemImage, identifier: "message", severity: .failure)

  /// Makes the button of the host of the tests.
  ///
  /// - Parameter perform: The closure that a press calls.
  /// - Returns: The button.
  static func openSettings(perform: @escaping @MainActor () -> Void = {}) -> StatusBar.Action {
    StatusBar.Action(
      title: "Open Models Settings", systemImage: EditorSymbol.action(.reload).systemImage,
      identifier: "open-settings", isEnabled: true, perform: perform)
  }

  @Test func aBarWithOneButtonHasNoDismissButton() {
    let bar = StatusBar(message: Self.message, action: Self.openSettings(), identifier: "bar")

    #expect(bar.action?.identifier == "open-settings")
    #expect(bar.dismiss == nil)
    #expect(bar.identifier == "bar")
  }

  @Test func aBarKeepsItsButtonAndItsDismissButton() {
    let bar = StatusBar(
      message: Self.message, action: Self.openSettings(),
      dismiss: .makeDismiss(identifier: "dismiss", perform: {}), identifier: "bar")

    #expect(bar.action?.title == "Open Models Settings")
    #expect(bar.action?.identifier == "open-settings")
    #expect(bar.dismiss?.title == "Dismiss")
    #expect(bar.dismiss?.identifier == "dismiss")
    #expect(bar.identifier == "bar")
  }

  @Test func eachButtonOfABarRunsItsOwnClosure() {
    var presses: [String] = []
    let bar = StatusBar(
      message: Self.message, action: Self.openSettings { presses.append("open-settings") },
      dismiss: .makeDismiss(identifier: "dismiss") { presses.append("dismiss") })

    bar.action?.perform?()
    #expect(presses == ["open-settings"])
    bar.dismiss?.perform?()
    #expect(presses == ["open-settings", "dismiss"])
  }
}
