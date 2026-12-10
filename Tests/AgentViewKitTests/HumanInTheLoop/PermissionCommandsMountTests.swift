import EditorCommands
import EditorCommandsUI
import Foundation
import Testing

@testable import AgentViewKit

/// Tests of the commands that a permission card binds at its own scope, and
/// at the scope of its comment row, each run with no key (D259, cards
/// ^rg5d8st, ^a5z7k8t and ^y9b0k3f).
///
/// The card has no default action: a permission request is a choice that a
/// person must read before it acts (D259, HIG Alerts). Reject with Comment
/// (`agent.rejectWithComment`) is the default action of the comment row, and
/// it takes Return from the field of the row.
@Suite @MainActor struct PermissionCommandsMountTests {
  /// A production change that fails this test: the card binds a default
  /// action, so Return on a focused card answers the request (D259).
  @Test func theCardHasNoDefaultAction() {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath) == nil)
    #expect(bed.pressReturn(at: bed.cardPath))
    #expect(bed.runs == ["drillIn"])
  }

  /// A production change that fails this test: Reject with Comment… is no
  /// command of the card, so only a press of a button shows the comment row.
  @Test func rejectWithCommentAtTheCardShowsTheCommentRow() {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    #expect(bed.system.registry.perform(.rejectWithComment, at: bed.cardPath, payload: nil))

    #expect(bed.runs == ["showComment"])
  }

  /// A production change that fails this test: Reject with Comment… is
  /// available for a request with no reject-once option.
  @Test func rejectWithCommentIsNotAvailableWithNoRejectOnceOption() {
    let bed = PermissionCommandsBed(canRejectWithComment: false)
    defer { bed.detach() }

    #expect(!bed.system.registry.perform(.rejectWithComment, at: bed.cardPath, payload: nil))
    #expect(bed.runs.isEmpty)
  }

  /// A production change that fails this test: the card command of Reject
  /// with Comment… has no ellipsis, although it asks for more input.
  @Test func theCardTitleOfRejectWithCommentEndsWithAnEllipsis() throws {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    let row = try #require(bed.system.registry.row(of: .rejectWithComment, at: bed.cardPath))

    #expect(row.title == "Reject with Comment…")
  }

  /// A production change that fails this test: the comment row binds no
  /// default action with `takesReturnInFields`, so Return in its field
  /// runs the commit of the field and rejects nothing.
  @Test func returnInTheFieldOfTheCommentRowRunsRejectWithComment() {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    #expect(bed.pressReturn(at: bed.fieldPath))

    #expect(bed.runs == ["sendComment"])
  }

  /// A production change that fails this test: the confirm button of the
  /// comment row keeps the title "Send".
  @Test func theTitleOfRejectWithCommentInTheCommentRowIsRejectWithComment() throws {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    let row = try #require(bed.system.registry.row(of: .rejectWithComment, at: bed.commentPath))

    #expect(row.title == "Reject with Comment")
  }

  /// A production change that fails this test: Cancel at the card is not
  /// the Cancel Request command, so Esc does not cancel the request.
  @Test func cancelAtTheCardCancelsTheRequest() {
    let bed = PermissionCommandsBed()
    defer { bed.detach() }

    #expect(bed.system.registry.perform(.cancel, at: bed.cardPath, payload: nil))

    #expect(bed.runs == ["cancel"])
  }

  /// A production change that fails this test: Cancel Request stays
  /// available after the request resolved, so Esc cancels a request that
  /// does not wait.
  @Test func cancelIsNotAvailableAfterTheRequestResolves() {
    let bed = PermissionCommandsBed(isPending: false)
    defer { bed.detach() }

    #expect(!bed.system.registry.perform(.cancel, at: bed.cardPath, payload: nil))
  }

  /// A production change that fails this test: the terminal link of the
  /// card is no command.
  @Test func showTerminalShowsTheTerminal() throws {
    let bed = PermissionCommandsBed(hasTerminal: true)
    defer { bed.detach() }
    let row = try #require(bed.system.registry.row(of: .toggleTerminal, at: bed.cardPath))
    #expect(row.title == "Show Terminal")

    #expect(bed.system.registry.perform(.toggleTerminal, at: bed.cardPath, payload: nil))

    #expect(bed.runs == ["toggleTerminal"])
  }

  /// A production change that fails this test: the title of the terminal
  /// command does not follow the terminal that the card shows.
  @Test func theTerminalCommandIsHideTerminalWhileTheTerminalShows() throws {
    let bed = PermissionCommandsBed(hasTerminal: true, showsTerminal: true)
    defer { bed.detach() }

    let row = try #require(bed.system.registry.row(of: .toggleTerminal, at: bed.cardPath))

    #expect(row.title == "Hide Terminal")
  }

  /// A production change that fails this test: the terminal command is
  /// available on a card with no terminal.
  @Test func theTerminalCommandIsNotAvailableWithNoTerminal() {
    let bed = PermissionCommandsBed(hasTerminal: false)
    defer { bed.detach() }

    #expect(!bed.system.registry.perform(.toggleTerminal, at: bed.cardPath, payload: nil))
  }

  /// A production change that fails this test: a detach keeps the default
  /// action of the comment row, so Return runs Reject with Comment of a row
  /// that is not on screen.
  @Test func aDetachRemovesTheCommandsOfTheCardAndOfTheRow() {
    let bed = PermissionCommandsBed()

    bed.detach()

    #expect(bed.system.registry.definition(for: .rejectWithComment, at: bed.cardPath) == nil)
    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.commentPath) == nil)
  }
}

/// One permission card in a command system: a window that binds Return to a
/// stand-in of `nav.drillIn`, the scope of the card with its mount, and the
/// scope of the comment row with its mount and a field.
@MainActor final class PermissionCommandsBed {
  /// The command system.
  let system = CommandSystem()

  /// The mount of the card.
  let cardMount = PermissionCommandsMount(place: .card)

  /// The mount of the comment row.
  let commentMount = PermissionCommandsMount(place: .commentRow)

  /// The path of the window.
  let windowPath = FocusPath.root(FocusSegment(kind: "window"))

  /// The path of the scope of the card.
  let cardPath: FocusPath

  /// The path of the scope of the comment row.
  let commentPath: FocusPath

  /// The path of the scope of the field of the comment row.
  let fieldPath: FocusPath

  /// The id of the stand-in of `edit.commit` in the field scope.
  static let commitStandIn = CommandID("test.commitEdit")

  /// The names of the actions that ran, in order.
  private(set) var runs: [String] = []

  /// Makes the bed and attaches the two mounts.
  ///
  /// - Parameters:
  ///   - isPending: Tells if the request still waits.
  ///   - canRejectWithComment: Tells if the request has a reject-once option.
  ///   - hasTerminal: Tells if the card shows a terminal link.
  ///   - showsTerminal: Tells if the card shows its terminal.
  init(
    isPending: Bool = true, canRejectWithComment: Bool = true, hasTerminal: Bool = false, showsTerminal: Bool = false
  ) {
    let request = UUID()
    cardPath = windowPath.appending(AgentScopeKind.request(request))
    commentPath = cardPath.appending(AgentScopeKind.permissionComment(request))
    fieldPath = commentPath.appending(FocusSegment(kind: "field"))
    var registry = CommandRegistry()
    for path in [windowPath, cardPath, commentPath, fieldPath] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    registry.register(
      CommandDefinition(id: "test.drillIn", title: .static("Drill In"), keys: StandardChords.defaultActionKeys) {
        [unowned self] _ in PermissionCommandsStandIn { self.runs.append("drillIn") }
      }, at: windowPath)
    registry.register(
      CommandDefinition(id: Self.commitStandIn, title: .static("Commit Edit")) { [unowned self] _ in
        PermissionCommandsStandIn { self.runs.append("commitEdit") }
      }, at: fieldPath)
    for (mode, chord) in StandardChords.defaultActionKeys {
      registry.bindKey(
        chord.asSequence, to: .command(Self.commitStandIn), mode: mode, at: fieldPath,
        source: Self.commitStandIn, yieldsTo: .defaultAction)
    }
    system.registry = registry
    var blocks = PermissionCommandBlocks()
    blocks.isPending = { isPending }
    blocks.cancel = { [unowned self] in runs.append("cancel") }
    blocks.canRejectWithComment = { canRejectWithComment }
    blocks.showComment = { [unowned self] _ in runs.append("showComment") }
    blocks.sendComment = { [unowned self] _ in runs.append("sendComment") }
    blocks.hasTerminal = { hasTerminal }
    blocks.showsTerminal = { showsTerminal }
    blocks.toggleTerminal = { [unowned self] in runs.append("toggleTerminal") }
    cardMount.update(blocks)
    commentMount.update(blocks)
    cardMount.attach(to: system, at: cardPath)
    commentMount.attach(to: system, at: commentPath)
  }

  /// Detaches the two mounts.
  func detach() {
    commentMount.detach()
    cardMount.detach()
  }

  /// Presses Return at a scope.
  ///
  /// - Parameter path: The scope.
  /// - Returns: `true` when a binding handled the key.
  func pressReturn(at path: FocusPath) -> Bool {
    system.registry.performKey(KeyChord.return.asSequence, mode: .cua, at: path)
  }
}

/// A command that is always available and runs its action.
nonisolated private struct PermissionCommandsStandIn: EditorCommands.Command {
  /// The action of the command.
  let action: @MainActor () -> Void

  /// The id of the command.
  var id: CommandID { "test.standIn" }

  /// The title of the command.
  var title: String { "Stand-In" }

  /// Always available.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `.available`.
  func availability(in context: CommandContext) -> Availability { .available }

  /// Runs the action.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true`.
  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated { action() }
    return true
  }
}
