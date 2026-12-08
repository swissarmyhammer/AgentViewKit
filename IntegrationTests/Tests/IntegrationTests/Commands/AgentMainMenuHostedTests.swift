@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

/// Tests for the agent commands in the main menu of a window (D41).
///
/// Each test builds the real `NSMenu` of one top-level menu with the
/// EditorKit `NSMenuMirror`, at the path that has the focus, and opens it, as
/// AppKit does when the user opens the menu or presses a key equivalent. The
/// menu runs the same command as the context menu of the item.
///
/// A change that the test makes on the main actor is followed by one render
/// pass. A frame of the agent is followed by a wait for the model value that
/// the frame is certain to change, and then by one render pass.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentMainMenuHostedTests {
  /// The virtual key code of the `C` key on an ANSI keyboard.
  static let cKeyCode: UInt16 = 0x08

  /// Builds the `NSMenu` of `menuPath` at `path`, and fills it as AppKit
  /// does before the menu opens.
  ///
  /// - Parameters:
  ///   - menuPath: The top-level menu.
  ///   - path: The path that has the focus.
  ///   - system: The command system of the window.
  /// - Returns: The menu and its mirror. The menu holds its delegate weakly,
  ///   so the caller keeps the mirror.
  static func openMenu(
    _ menuPath: MenuPath, at path: FocusPath, in system: CommandSystem
  ) -> (menu: NSMenu, mirror: NSMenuMirror) {
    let mirror = NSMenuMirror(system: system, menuPath: menuPath) { path }
    let menu = NSMenu(title: menuPath.rawValue)
    menu.delegate = mirror
    mirror.menuNeedsUpdate(menu)
    return (menu, mirror)
  }

  /// The item of `verb` in `menu`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - menu: The menu.
  /// - Returns: The item, or `nil` when the menu does not show the verb.
  static func item(of verb: AgentCommandVerb, in menu: NSMenu) -> NSMenuItem? {
    menu.items.first { $0.title == verb.title }
  }

  /// Makes a key-down event of Command-C.
  ///
  /// - Returns: The event.
  static func commandCEvent() throws -> NSEvent {
    try #require(NSEvent.makeKeyEvent(characters: "c", keyCode: cKeyCode, modifiers: .command))
  }

  /// Shows a thread with one user message, and gives the focus to the row of
  /// the message.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  ///   - pasteboard: The pasteboard of the copy commands.
  /// - Returns: The harness and the path of the message that has the focus.
  static func focusMessage(
    of session: ScriptedSession, in system: CommandSystem, pasteboard: NSPasteboard
  ) async throws -> (harness: HostedViewHarness<some View>, path: FocusPath) {
    let harness = AgentCommandScopeHostedTests.mount(
      session: session, system: system, outerScope: false, pasteboard: pasteboard)
    try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: harness)
    let entry = try #require(session.model.transcript.first)
    let message = AgentCommandScopeHostedTests.path(
      of: AgentScopeKind.message(rowKey: entry.rowKey), in: session.model)
    try #require(system.geometry.requestFocus(at: message))
    let focused = AgentNavigationHostedTests.focusedItem(among: [message], in: system, window: harness.window)
    return (harness, try #require(focused))
  }

  // MARK: - Copy Message

  @Test func copyMessageInTheEditMenuCopiesTheFocusedMessage() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let focused = try await Self.focusMessage(of: session, in: system, pasteboard: pasteboard)
      defer { focused.harness.close() }
      let edit = Self.openMenu(.edit, at: focused.path, in: system)
      let item = try #require(Self.item(of: .copyMessage, in: edit.menu))
      try #require(item.isEnabled)

      edit.menu.performActionForItem(at: edit.menu.index(of: item))

      #expect(pasteboard.string(forType: .string) == AgentCommandScopeHostedTests.message)
    }
  }

  @Test func copyMessageInTheEditMenuIsDisabledWithNoMessageFocused() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = AgentCommandScopeHostedTests.mount(session: session, system: system, outerScope: false)
    defer { harness.close() }
    try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: harness)
    let thread = AgentCommandScopeHostedTests.path(of: session.model)

    let edit = Self.openMenu(.edit, at: thread, in: system)

    #expect(Self.item(of: .copyMessage, in: edit.menu)?.isEnabled == false)
  }

  /// The role `std.copy` at the path of a focused message of a thread view
  /// runs Copy Message at the scope of the transcript. Edit > Copy runs this
  /// role at the focus through the window responder of EditorKit, which the
  /// EditorKit suite of the Edit menu tests (`EditMenuRoleHostedTests`), so
  /// Command-C copies the message, as Copy in Mail copies the selected
  /// message. The test resolves the role at the path that the views give.
  ///
  /// A production change that fails this test: the transcript of a thread
  /// view is not a scope around its messages, or it binds no copy role, so
  /// Edit > Copy at a message copies nothing or the whole thread.
  @Test func theCopyRoleAtTheFocusedMessageCopiesTheMessage() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let focused = try await Self.focusMessage(of: session, in: system, pasteboard: pasteboard)
      defer { focused.harness.close() }
      let transcript = AgentKeyScope.transcript.path(
        inThreadAt: AgentCommandScopeHostedTests.path(of: session.model))

      let outcome = system.registry.resolveRole(.copy, from: focused.path)

      #expect(outcome == .ran(handlingScope: transcript))
      #expect(pasteboard.string(forType: .string) == AgentCommandScopeHostedTests.message)
    }
  }

  /// Command-C is no key of an agent verb. It stays the key of the Copy row
  /// of the system Edit menu, whose `copy:` a text view takes first, so a
  /// text field keeps Command-C for its text. No agent row of the mirrored
  /// Edit menu takes Command-C, and the scope binds no agent command to it.
  ///
  /// A production change that fails this test: a copy verb gets Command-C as
  /// a key, which the key router of the window gives to the registry before
  /// a text view.
  @Test func commandCIsNoKeyOfAnAgentVerb() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let focused = try await Self.focusMessage(of: session, in: system, pasteboard: pasteboard)
      defer { focused.harness.close() }
      let edit = Self.openMenu(.edit, at: focused.path, in: system)
      let event = try Self.commandCEvent()
      let chord = try #require(KeyChordTranslator.chord(for: event))

      #expect(!edit.menu.performKeyEquivalent(with: event))
      #expect(pasteboard.string(forType: .string) == nil)
      #expect(system.registry.resolveKey(chord.asSequence, mode: .cua, at: focused.path) == .unbound)
    }
  }

  // MARK: - Approve and Reject

  /// The option of ``ScriptedSession/permissionParams`` that `verb` selects.
  ///
  /// - Parameter verb: Approve Request or Reject Request.
  /// - Returns: The `optionId`.
  static func optionID(selectedBy verb: AgentCommandVerb) -> String {
    verb == .approvePending ? AgentCommandFixtures.allowOptionID : AgentCommandFixtures.rejectOptionID
  }

  @Test(arguments: [AgentCommandVerb.approvePending, .rejectPending])
  func theSessionMenuAnswersTheFocusedRequest(verb: AgentCommandVerb) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    // The deck is beside the thread view, so the outer scope puts the cards
    // in the scope of the thread.
    let harness = AgentCommandScopeHostedTests.mount(session: session, system: system, outerScope: true)
    defer { harness.close() }
    let request = try await session.sendPermissionRequest(
      id: AgentCommandScopeHostedTests.agentRequestID, rendering: harness)
    let path = AgentCommandScopeHostedTests.path(of: AgentScopeKind.request(request), in: session.model)
    let sessionMenu = Self.openMenu(.session, at: path, in: system)
    let item = try #require(Self.item(of: verb, in: sessionMenu.menu))
    try #require(item.isEnabled)

    sessionMenu.menu.performActionForItem(at: sessionMenu.menu.index(of: item))
    let result = await session.result(ofRequest: AgentCommandScopeHostedTests.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == Self.optionID(selectedBy: verb))
  }
}
