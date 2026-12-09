import EditorCommands
import EditorCommandsUI
import Foundation
import Testing

@testable import AgentViewKit

/// Tests of Submit Answer (`agent.submitElicitation`) as the default action of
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

  /// A production change that fails this test: Submit Answer claims Return
  /// while the form is not complete, so Return stops at the card and the next
  /// binding of Return (`nav.drillIn`) does not run.
  @Test func returnOnAnIncompleteFormGoesOnToTheNextBinding() {
    let bed = ElicitationDefaultActionBed(isComplete: false)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn())

    #expect(bed.runs == ["drillIn"])
  }

  /// A production change that fails this test: Submit Answer claims the
  /// default action while the form is not complete, so the default action of
  /// the enclosing host does not run.
  @Test func returnOnAnIncompleteFormRunsTheDefaultActionOfTheHost() {
    let bed = ElicitationDefaultActionBed(isComplete: false, hostDefaultAction: true)
    defer { bed.mount.detach() }

    #expect(bed.pressReturn())

    #expect(bed.runs == ["hostDefault"])
  }

  /// A production change that fails this test: the card binds Submit Answer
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
  }

  /// A production change that fails this test: the definition of Submit
  /// Answer binds Return of its own, next to the role, so Return has two
  /// bindings at the card.
  @Test func submitAnswerHasNoKeyOfItsOwn() {
    let definition = CommandDefinition.submitElicitation(isAvailable: { true }) {}

    #expect(definition.keys.isEmpty)
  }

  /// A production change that fails this test: a detach keeps the default
  /// action, so Return runs Submit Answer of a card that is not on screen.
  @Test func aDetachRemovesTheDefaultAction() {
    let bed = ElicitationDefaultActionBed(isComplete: true)

    bed.mount.detach()

    #expect(bed.system.registry.roleBinding(for: .defaultAction, at: bed.cardPath) == nil)
    #expect(bed.pressReturn())
    #expect(bed.runs == ["drillIn"])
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

  /// The names of the actions that ran, in order.
  private(set) var runs: [String] = []

  /// Makes the bed and attaches the mount at the scope of the card.
  ///
  /// - Parameters:
  ///   - isComplete: Tells if the form is complete.
  ///   - submits: Tells if the card has a submit block.
  ///   - hostDefaultAction: Tells if the host binds a default action of its
  ///     own.
  init(isComplete: Bool, submits: Bool = true, hostDefaultAction: Bool = false) {
    hostPath = windowPath.appending(FocusSegment(kind: "host"))
    cardPath = hostPath.appending(AgentScopeKind.elicitation(UUID()))
    var registry = CommandRegistry()
    for path in [windowPath, hostPath, cardPath] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    registry.register(
      CommandDefinition(id: "test.drillIn", title: .static("Drill In"), keys: StandardChords.defaultActionKeys) {
        [unowned self] _ in ElicitationDefaultActionStandIn { self.runs.append("drillIn") }
      }, at: windowPath)
    if hostDefaultAction {
      registry.bindDefaultAction(
        CommandDefinition(id: "test.hostDefault", title: .static("Host Default")) { [unowned self] _ in
          ElicitationDefaultActionStandIn { self.runs.append("hostDefault") }
        }, at: hostPath)
    }
    system.registry = registry
    var blocks = ElicitationCommandBlocks()
    blocks.canSubmit = { isComplete }
    if submits {
      blocks.submit = { [unowned self] in runs.append("submit") }
    }
    mount.update(blocks)
    mount.attach(to: system, at: cardPath)
  }

  /// Presses Return in the CUA keymap at the scope of the card.
  ///
  /// - Returns: `true` when a binding handled the key.
  func pressReturn() -> Bool {
    system.registry.performKey(KeyChord.return.asSequence, mode: .cua, at: cardPath)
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
