import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import Foundation
import Testing

@testable import AgentViewKit

/// Tests of Send Answer (`agent.submitElicitation`) as the default action of
/// an elicitation card (`StandardRole.defaultAction`).
///
/// The one mount of the card (``ElicitationCommandsMount``) binds Submit
/// Answer with `CommandRegistry.bindDefaultAction(_:at:)` at the scope of the
/// card. Return runs it while the form is complete. While the form is not
/// complete, Return goes on to the default action of an enclosing scope, and
/// with none to the next binding of Return (`nav.drillIn`).
@Suite @MainActor struct ElicitationDefaultActionTests {
  /// A production change that fails this test: the card binds no default
  /// action, so Return on a complete form sends nothing.
  @Test func returnOnACompleteFormRunsSubmitAnswer() {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn())

    #expect(bed.runs == ["submit"])
  }

  /// A production change that fails this test: the default action binds
  /// Return only in the CUA keymap, so Return in the Vim (normal mode) or the
  /// Emacs keymap does not send a complete form.
  @Test(arguments: [KeymapMode.vim, .emacs])
  func returnOnACompleteFormRunsSubmitAnswerInEachMode(mode: KeymapMode) {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn(mode: mode))

    #expect(bed.runs == ["submit"])
  }

  /// A production change that fails this test: Send Answer claims Return
  /// while the form is not complete, so Return stops at the card and the next
  /// binding of Return (`nav.drillIn`) does not run.
  @Test func returnOnAnIncompleteFormGoesOnToTheNextBinding() {
    let bed = ElicitationDefaultActionBed(isComplete: false)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn())

    #expect(bed.runs == ["drillIn"])
  }

  /// A production change that fails this test: Send Answer claims the
  /// default action while the form is not complete, so the default action of
  /// the enclosing host does not run.
  @Test func returnOnAnIncompleteFormRunsTheDefaultActionOfTheHost() {
    let bed = ElicitationDefaultActionBed(isComplete: false, hostDefaultAction: true)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn())

    #expect(bed.runs == ["hostDefault"])
  }

  /// A production change that fails this test: the card binds Send Answer
  /// with no role, or at the path of the host, so the role is not offered at
  /// the scope of the card, or the host gets it.
  @Test func theRoleIsOfferedAtTheCardAndNotAtTheHost() throws {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    let binding = try #require(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath))

    guard case .offers = binding.policy else {
      Issue.record("The default action claims the role at the card: \(binding.policy)")
      return
    }
    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.hostPath) == nil)
    #expect(!bed.returnBindings(at: bed.cardPath).isEmpty)
    #expect(bed.returnBindings(at: bed.hostPath).isEmpty)
  }

  /// A production change that fails this test: the definition of Submit
  /// Answer binds Return of its own, next to the role, so Return has two
  /// bindings at the card.
  @Test func submitAnswerHasNoKeyOfItsOwn() {
    let definition = CommandDefinition.submitElicitation(isAvailable: { true }) { _ in }

    #expect(definition.keys.isEmpty)
  }

  /// A production change that fails this test: a detach keeps the default
  /// action, so Return runs Send Answer of a card that is not on screen.
  @Test func aDetachRemovesTheDefaultAction() {
    let bed = ElicitationDefaultActionBed(isComplete: true)

    bed.mount.detach()

    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath) == nil)
    #expect(bed.returnBindings(at: bed.cardPath).isEmpty)
    #expect(bed.pressReturn())
    #expect(bed.runs == ["drillIn"])
  }

  /// A production change that fails this test: an attach at a new path, for
  /// a new card id or a new scope, keeps the default action or its Return
  /// keys at the old path.
  @Test func anAttachAtANewPathRemovesTheDefaultActionAtTheOldPath() throws {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    bed.mount.attach(to: bed.system, at: bed.otherCardPath)

    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath) == nil)
    #expect(bed.returnBindings(at: bed.cardPath).isEmpty)
    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.otherCardPath) != nil)
    #expect(bed.pressReturn(at: bed.otherCardPath))
    #expect(bed.runs == ["submit"])
  }

  /// The Session menu row of Send Answer at a complete card shows Return
  /// as its key, as it did before the move to the default action role.
  ///
  /// A production change that fails this test: the row of Send Answer in
  /// the Session menu shows no Return.
  @Test func theSessionMenuRowOfSubmitAnswerShowsReturn() throws {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    let session = bed.system.registry.menuMirror(at: bed.cardPath).first { $0.path == .session }
    let row = try #require(session?.items.first { $0.id == .submitElicitation })

    #expect(row.isEnabled)
    #expect(row.keyEquivalent == KeyChord.return)
  }

  /// The context menu row of Send Answer at a complete card shows Return.
  ///
  /// `ContextMenuMirrorItem` of EditorKit has no key field. The context menu
  /// row comes from the row of the command at the clicked path
  /// (`CommandRegistry.row(of:at:mode:)`), so the test reads the key hint of
  /// that row.
  ///
  /// A production change that fails this test: the row of Send Answer in
  /// the context menu of the card is gone, or its row shows no Return.
  @Test func theContextMenuRowOfSubmitAnswerShowsReturn() throws {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    let item = try #require(
      bed.system.registry.contextMenuMirror(at: bed.cardPath).first { $0.id == .submitElicitation })
    let row = try #require(bed.system.registry.row(of: .submitElicitation, at: bed.cardPath))

    #expect(item.isEnabled)
    #expect(row.keyHint.map(KeyChord.init) == KeyChord.return)
  }

  /// A production change that fails this test: the card binds Send Answer
  /// with no `takesReturnInFields`, so the field keeps Return as its Commit
  /// Edit, Return in the field sends nothing, and the Session menu row of
  /// Send Answer shows no Return in the field.
  @Test func returnInAMultiLineFieldRunsSubmitAnswer() throws {
    let bed = ElicitationDefaultActionBed(isComplete: true, multiLineField: true)
    defer { bed.mount.detach() }

    let session = bed.system.registry.menuMirror(at: bed.fieldPath).first { $0.path == .session }
    let row = try #require(session?.items.first { $0.id == .submitElicitation })

    #expect(row.isEnabled)
    #expect(row.keyEquivalent == KeyChord.return)
    #expect(bed.pressReturn(at: bed.fieldPath))
    #expect(bed.runs == ["commitEdit", "submit"])
  }

  /// A production change that fails this test: Send Answer sends the
  /// answers and does not first run Commit Edit (`edit.commit`) at the path
  /// of the invocation, or runs it after the send.
  @Test func submitAnswerInAFieldCommitsTheEditAndThenSends() {
    let bed = ElicitationDefaultActionBed(isComplete: true, multiLineField: true)
    defer { bed.mount.detach() }

    #expect(bed.system.registry.perform(.submitElicitation, at: bed.fieldPath))

    #expect(bed.runs == ["commitEdit", "submit"])
  }

  /// A production change that fails this test: the card takes Shift-Return
  /// from a multi-line field for Send Answer, so a new line sends the form.
  @Test func shiftReturnInAMultiLineFieldRunsInsertNewLine() {
    let bed = ElicitationDefaultActionBed(isComplete: true, multiLineField: true)
    defer { bed.mount.detach() }

    #expect(bed.system.registry.performKey(StandardChords.newLine.asSequence, mode: .cua, at: bed.fieldPath))

    #expect(bed.runs == ["insertNewline"])
  }

  /// A production change that fails this test: Send Answer takes Return
  /// from the field while the form is not complete, so Return in the field
  /// does not run the Commit Edit of the field.
  @Test func returnInAFieldOfAnIncompleteFormRunsTheCommitOfTheField() {
    let bed = ElicitationDefaultActionBed(isComplete: false, multiLineField: true)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn(at: bed.fieldPath))
    #expect(bed.runs == ["commitEdit"])
  }

  /// A production change that fails this test: a card with no submit block,
  /// such as a URL card, binds a default action, so Return on it does not go
  /// on to the next binding.
  @Test func aCardWithNoSubmitBindsNoDefaultAction() {
    let bed = ElicitationDefaultActionBed(isComplete: true, submits: false)
    defer { bed.mount.detach() }

    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath) == nil)
    #expect(bed.pressReturn())
    #expect(bed.runs == ["drillIn"])
  }
}

/// One elicitation card in a command system: a window that binds Return to a
/// stand-in of `nav.drillIn`, a host scope, and the scope of the card, where
/// an ``ElicitationCommandsMount`` is attached.
@MainActor final class ElicitationDefaultActionBed {
  /// The command system.
  let system = CommandSystem()

  /// The mount of the card.
  let mount = ElicitationCommandsMount()

  /// The path of the window.
  let windowPath = FocusPath.root(FocusSegment(kind: "window"))

  /// The path of the host scope.
  let hostPath: FocusPath

  /// The path of the scope of the card.
  let cardPath: FocusPath

  /// The path of the scope of a second card in the host, for an attach at a
  /// new path.
  let otherCardPath: FocusPath

  /// The path of the scope of a multi-line answer field in the card.
  let fieldPath: FocusPath

  /// The names of the actions that ran, in order.
  private(set) var runs: [String] = []

  /// Makes the bed and attaches the mount at the scope of the card.
  ///
  /// - Parameters:
  ///   - isComplete: Tells if the form is complete.
  ///   - submits: Tells if the card has a submit block.
  ///   - canCancel: Tells if the card can cancel its request.
  ///   - hostDefaultAction: Tells if the host binds a default action of its
  ///     own.
  ///   - multiLineField: Tells if the field scope has the keys of an
  ///     EditorKit multi-line field: Return runs a stand-in of Commit Edit
  ///     (`edit.commit`) that yields to the default action of the card, and
  ///     Shift-Return runs a stand-in of Insert New Line
  ///     (`edit.insertNewline`) that does not yield.
  init(
    isComplete: Bool, submits: Bool = true, canCancel: Bool = true, hostDefaultAction: Bool = false,
    multiLineField: Bool = false
  ) {
    hostPath = windowPath.appending(FocusSegment(kind: "host"))
    cardPath = hostPath.appending(AgentScopeKind.elicitation(UUID()))
    otherCardPath = hostPath.appending(AgentScopeKind.elicitation(UUID()))
    fieldPath = cardPath.appending(FocusSegment(kind: "field"))
    var registry = CommandRegistry()
    for path in [windowPath, hostPath, cardPath, otherCardPath, fieldPath] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    registry.register(
      CommandDefinition(id: "test.drillIn", title: .static("Drill In"), keys: StandardChords.defaultActionKeys) {
        [unowned self] _ in ElicitationDefaultActionStandIn { self.runs.append("drillIn") }
      }, at: windowPath)
    if multiLineField {
      registerMultiLineFieldKeys(in: &registry)
    }
    if hostDefaultAction {
      registry.bindDefaultAction(
        CommandDefinition(id: "test.hostDefault", title: .static("Host Default")) { [unowned self] _ in
          ElicitationDefaultActionStandIn { self.runs.append("hostDefault") }
        }, at: hostPath)
    }
    system.registry = registry
    var blocks = ElicitationCommandBlocks()
    blocks.canSubmit = { isComplete }
    blocks.canCancel = { canCancel }
    blocks.cancel = { [unowned self] in runs.append("cancel") }
    if submits {
      blocks.submit = { [unowned self] in runs.append("submit") }
    }
    mount.update(blocks)
    mount.attach(to: system, at: cardPath)
  }

  /// Registers the stand-ins of the commands of a multi-line field at the
  /// field scope: Commit Edit on Return, which yields to the default action
  /// of the card, and Insert New Line on Shift-Return, which does not yield.
  ///
  /// - Parameter registry: The registry of the bed.
  private func registerMultiLineFieldKeys(in registry: inout CommandRegistry) {
    registry.register(
      CommandDefinition(id: .commitEdit, title: .static("Commit Edit")) { [unowned self] _ in
        ElicitationDefaultActionStandIn { self.runs.append("commitEdit") }
      }, at: fieldPath)
    for (mode, chord) in StandardChords.defaultActionKeys {
      registry.bindKey(
        chord.asSequence, to: .command(.commitEdit), mode: mode, at: fieldPath,
        source: .commitEdit, yieldsTo: .defaultAction)
    }
    registry.register(
      CommandDefinition(id: .insertNewline, title: .static("Insert New Line"), keys: [.cua: StandardChords.newLine]) {
        [unowned self] _ in ElicitationDefaultActionStandIn { self.runs.append("insertNewline") }
      }, at: fieldPath)
  }

  /// Presses Return at a scope.
  ///
  /// - Parameters:
  ///   - mode: The keymap mode.
  ///   - path: The scope, or `nil` for the scope of the card.
  /// - Returns: `true` when a binding handled the key.
  func pressReturn(mode: KeymapMode = .cua, at path: FocusPath? = nil) -> Bool {
    system.registry.performKey(KeyChord.return.asSequence, mode: mode, at: path ?? cardPath)
  }

  /// The bindings of Return in each keymap mode at exactly `path`.
  ///
  /// - Parameter path: The scope.
  /// - Returns: The bindings of Return at `path`, in the CUA, the Emacs and
  ///   the Vim keymap.
  func returnBindings(at path: FocusPath) -> [KeymapBinding] {
    [KeymapMode.cua, .emacs, .vim].flatMap { mode in
      system.registry.keymapStack(for: mode, at: path).bindings(for: KeyChord.return.asSequence)
    }
  }
}

/// A command that is always available and runs its action.
nonisolated private struct ElicitationDefaultActionStandIn: EditorCommands.Command {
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
