import AgentViewKitStyle
import EditorCommands
import Testing

/// Checks the command form of ``StatusBar/Action``: a button that names a
/// command and holds no title, symbol or closure of its own.
@Suite @MainActor struct StatusBarCommandActionTests {
  /// The command of the tests.
  static let command: CommandID = "snapshot.reload"

  /// Makes the command form of the tests.
  ///
  /// - Parameters:
  ///   - hint: The accessibility hint, or `nil` for none.
  ///   - isIconOnly: Whether the button shows only its symbol.
  /// - Returns: The action.
  static func action(hint: String? = nil, isIconOnly: Bool = false) -> StatusBar.Action {
    StatusBar.Action(command: command, identifier: "reload", hint: hint, isIconOnly: isIconOnly)
  }

  @Test func theCommandFormNamesItsCommand() {
    #expect(Self.action().command == Self.command)
  }

  @Test func theCommandFormKeepsItsIdentifier() {
    #expect(Self.action().identifier == "reload")
  }

  @Test func theCommandFormHoldsNoClosure() {
    #expect(Self.action().perform == nil)
  }

  @Test func theCommandFormHoldsNoTitleOfItsOwn() {
    #expect(Self.action().title == nil)
  }

  @Test func theCommandFormHoldsNoSymbolOfItsOwn() {
    #expect(Self.action().systemImage == nil)
  }

  @Test func theCommandFormLeavesTheAvailabilityToTheCommand() {
    #expect(Self.action().isEnabled)
  }

  @Test func theCommandFormKeepsItsHint() {
    #expect(Self.action(hint: "Reads the latest state again.").hint == "Reads the latest state again.")
  }

  @Test func theCommandFormCanShowOnlyItsSymbol() {
    #expect(Self.action(isIconOnly: true).isIconOnly)
  }

  @Test func theClosureFormNamesNoCommand() {
    let action = StatusBar.Action(title: "Retry", systemImage: "arrow.clockwise", identifier: "retry", isEnabled: true) {}

    #expect(action.command == nil)
  }
}
