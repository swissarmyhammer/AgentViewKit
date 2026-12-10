import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests of ``OwnScopeCommandView``: an item adds its commands at its own
/// scope, also when its content in that scope is only the button of one of
/// those commands (card ^y9b0k3f), such as the chevron of a reasoning block
/// or a suggestion chip.
///
/// The views are in an `NSHostingView` with no window, so no test shows a
/// window, takes the focus or waits.
@Suite @MainActor struct OwnScopeCommandViewTests {
  /// The segment of the scope of the item of the tests.
  static let segment = FocusSegment(kind: "ownScopeTests", id: "item-1")

  /// The command that the item adds.
  static let command = CommandID("ownScopeTests.run")

  /// The title of the command.
  static let title = "Run Item"

  /// An item in its own scope, whose content in that scope is only the
  /// button of its command, in a host with no window, laid out one time.
  ///
  /// - Parameter system: The command system of the host.
  /// - Returns: The host.
  static func mountItem(in system: CommandSystem) -> NSHostingView<some View> {
    let hosting = NSHostingView(
      rootView: OwnScopeCommandView(segment: segment) {
        [.kitAction(KitCommandPresentation(id: command, title: title)) {}]
      } bound: {
        EditorButton(command: command)
      } unbound: {
        EditorButton(LocalizedStringResource(stringLiteral: title)) {}
      }
      .commandScope(segment: segment)
      .commandSystem(system))
    StyleViewHost.layOut(hosting)
    return hosting
  }

  /// A production change that fails this test: the item adds its commands
  /// on the command button alone. The button draws nothing until its
  /// command is registered, so the contribution never appears, and the
  /// command never registers.
  @Test func anItemWhoseContentIsItsCommandButtonAddsTheCommand() {
    let system = CommandSystem()
    let hosting = Self.mountItem(in: system)

    withExtendedLifetime(hosting) {
      #expect(system.registry.definition(for: Self.command, at: .root(Self.segment)) != nil)
    }
  }
}
