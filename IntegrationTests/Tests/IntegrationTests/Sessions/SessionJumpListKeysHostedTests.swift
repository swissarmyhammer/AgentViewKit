import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The window of one test: the Jump to Session list of the sessions of
/// ``SessionJumpListFixtures``, as the sheet of a thread shows it. The list
/// is the root scope of the window, under the command system and the key
/// router of the window (`.commandKeyRouting()`). A key goes through the
/// application (`HostedViewHarness.sendKey(_:modifiers:)`).
@MainActor private struct JumpListBed {
  /// The scripted session of the tree.
  let session: ScriptedSession

  /// The command system of the window.
  let system: CommandSystem

  /// The raw id of each chosen session, in order.
  let chosen: ReportRecorder<String>

  /// One value for each run of the close action of the host.
  let closes: ReportRecorder<Bool>

  /// The harness that shows the window.
  let harness: HostedViewHarness<AnyView>

  /// The path of the scope of the list.
  static let path = FocusPath.root(SessionJumpList.segment)

  /// Opens the scripted tree, shows its jump list, and waits until the list
  /// registered Close Jump List.
  ///
  /// - Throws: An issue when the list registered no Close Jump List.
  init() async throws {
    let session = try await SessionJumpListFixtures.openSession()
    let system = CommandSystem()
    let chosen = ReportRecorder<String>()
    let closes = ReportRecorder<Bool>()
    let choose = chosen.report
    let close = closes.report
    self.session = session
    self.system = system
    self.chosen = chosen
    self.closes = closes
    harness = HostedViewHarness(
      AnyView(
        SessionJumpList(
          agent: SessionJumpListFixtures.agent, entries: session.model.jumpEntries, close: { close(true) }
        ) { choose($0.rawValue) }
        .commandKeyRouting()
        .commandSystem(system)),
      size: HostedViewHarness<AnyView>.defaultSize)
    harness.render()
    try #require(system.registry.definition(for: .cancel, at: Self.path) != nil)
  }

  /// Closes the window and the scripted session.
  func close() {
    harness.close()
    session.close()
  }

  /// The raw id of the child of ``SessionJumpListFixtures`` whose title
  /// starts with `prefix`.
  ///
  /// - Parameter prefix: The start of the title.
  /// - Returns: The raw id.
  /// - Throws: An issue when no child has such a title.
  static func childID(titled prefix: String) throws -> String {
    try #require(SessionJumpListFixtures.children.first { $0.title.hasPrefix(prefix) }).id.rawValue
  }
}

/// The keys of the Jump to Session list (cards ^a5z7k8t and ^rzf0y6k): Return
/// and Command-Return in the filter field run Go to Session
/// (`agent.jumpToSession`), the default action of the list, and Esc runs
/// Close Jump List (`edit.cancel`) at the scope of the list. The filter field
/// only keeps its text on a commit.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionJumpListKeysHostedTests {
  /// The query that the tests type: it matches one session, the auditor.
  static let query = "auditor"

  /// A production change that fails this test: Return or Command-Return in
  /// the filter field only commits the text, or the field runs a closure of
  /// its own in place of Go to Session.
  @Test(arguments: SingleLineFieldChecks.submitModifiers)
  func returnInTheFilterFieldGoesToTheFirstShownSession(modifiers: SwiftUI.EventModifiers) async throws {
    let bed = try await JumpListBed()
    defer { bed.close() }

    try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionJumpList.fieldIdentifier, in: bed.harness, thenPress: .return,
      modifiers: modifiers)

    #expect(bed.chosen.values == [try JumpListBed.childID(titled: "Auditor")])
  }

  /// A production change that fails this test: Return with no shown session
  /// runs Go to Session, or the field loses its text.
  @Test func returnInTheFilterFieldWithNoMatchKeepsTheText() async throws {
    let bed = try await JumpListBed()
    defer { bed.close() }
    let unmatched = "nothing matches"

    let textView = try SingleLineFieldChecks.type(
      unmatched, intoFieldWith: SessionJumpList.fieldIdentifier, in: bed.harness, thenPress: .return)

    #expect(bed.chosen.values.isEmpty)
    #expect(textView.string == unmatched)
  }

  /// A production change that fails this test: the first Esc in the filter
  /// field closes the list, so a person cannot cancel the edit alone.
  @Test func escapeInTheFilterFieldCancelsTheEditAndKeepsTheList() async throws {
    let bed = try await JumpListBed()
    defer { bed.close() }

    try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionJumpList.fieldIdentifier, in: bed.harness, thenPress: .escape)

    #expect(bed.closes.values.isEmpty)
  }

  /// A production change that fails this test: Esc in the filter field
  /// keeps the typed text, so the person cannot put the field back to its
  /// text before the edit.
  @Test func escapeInTheFilterFieldPutsBackTheTextBeforeTheEdit() async throws {
    let bed = try await JumpListBed()
    defer { bed.close() }

    let textView = try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionJumpList.fieldIdentifier, in: bed.harness, thenPress: .escape)

    #expect(textView.string.isEmpty)
  }

  /// A production change that fails this test: Esc after the edit of the
  /// field ends does not run Close Jump List, or runs a session.
  @Test func escapeAfterTheEditEndsRunsCloseJumpList() async throws {
    let bed = try await JumpListBed()
    defer { bed.close() }
    try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionJumpList.fieldIdentifier, in: bed.harness, thenPress: .escape)
    try #require(bed.closes.values.isEmpty)

    try bed.harness.sendKey(.escape)

    #expect(bed.closes.values == [true])
    #expect(bed.chosen.values.isEmpty)
  }
}
