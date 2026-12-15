import EditorCommands
import EditorCommandsUI
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests of Select Next Option (`agent.selectNextChoice`), Select Previous
/// Choice (`agent.selectPreviousChoice`) and Press (`control.press`) of the
/// radio group of a single-choice field. Each test runs a command with no key: a perform of
/// the registry at the path of the group.
@Suite @MainActor struct ElicitationChoiceCommandsTests {
  /// The values of the options of the group.
  static let values = ["red", "green", "blue"]

  /// One radio group in a command system: the target of the group with an
  /// answer that the bed holds, and its commands at the path of the group.
  @MainActor final class Bed {
    /// The command system.
    let system = CommandSystem()

    /// The path of the scope of the group.
    let path = FocusPath.root(FocusSegment(kind: "card")).appending(AgentScopeKind.elicitationChoices("color"))

    /// The target of the group.
    let target = ElicitationChoiceTarget()

    /// The answer of the field.
    var answer: String?

    /// Makes the bed with the answer `answer`.
    ///
    /// - Parameter answer: The first answer of the field, or `nil`.
    init(answer: String?) {
      self.answer = answer
      target.values = ElicitationChoiceCommandsTests.values
      target.answer = Binding(get: { [unowned self] in self.answer }, set: { [unowned self] in self.answer = $0 })
      var registry = CommandRegistry()
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
      ElicitationChoiceRegistration.register(target, at: path, into: &registry)
      system.registry = registry
    }

    /// Runs `id` at the path of the group, with no key.
    ///
    /// - Parameter id: The command.
    /// - Returns: `true` when the command ran.
    func perform(_ id: CommandID) -> Bool {
      system.registry.perform(id, at: path)
    }
  }

  /// A production change that fails this test: Select Next Option does not
  /// select the option after the selected option.
  @Test func selectNextChoiceSelectsTheNextOption() {
    let bed = Bed(answer: "red")

    #expect(bed.perform(.selectNextChoice))

    #expect(bed.answer == "green")
  }

  /// A production change that fails this test: Select Previous Option does
  /// not select the option before the selected option.
  @Test func selectPreviousChoiceSelectsThePreviousOption() {
    let bed = Bed(answer: "blue")

    #expect(bed.perform(.selectPreviousChoice))

    #expect(bed.answer == "green")
  }

  /// A production change that fails this test: with no selected option,
  /// Select Next Option does not select the first option.
  @Test func selectNextChoiceWithNoAnswerSelectsTheFirstOption() {
    let bed = Bed(answer: nil)

    #expect(bed.perform(.selectNextChoice))

    #expect(bed.answer == "red")
  }

  /// A production change that fails this test: with no selected option,
  /// Select Previous Option does not select the last option.
  @Test func selectPreviousChoiceWithNoAnswerSelectsTheLastOption() {
    let bed = Bed(answer: nil)

    #expect(bed.perform(.selectPreviousChoice))

    #expect(bed.answer == "blue")
  }

  /// A production change that fails this test: Select Next Option wraps to
  /// the first option at the last option, or is available there, so the
  /// Down Arrow does not go on to the next binding.
  @Test func selectNextChoiceAtTheLastOptionIsUnavailable() {
    let bed = Bed(answer: "blue")

    #expect(bed.system.registry.availability(of: .selectNextChoice, at: bed.path) == .noNextChoice)
  }

  /// A production change that fails this test: Select Previous Option is
  /// available at the first option.
  @Test func selectPreviousChoiceAtTheFirstOptionIsUnavailable() {
    let bed = Bed(answer: "red")

    #expect(bed.system.registry.availability(of: .selectPreviousChoice, at: bed.path) == .noPreviousChoice)
  }

  /// A production change that fails this test: the Down Arrow is not a key
  /// of Select Next Option.
  @Test func theDownArrowRunsSelectNextChoice() {
    let bed = Bed(answer: "red")

    #expect(bed.system.registry.performKey(StandardChords.down.asSequence, mode: .cua, at: bed.path))

    #expect(bed.answer == "green")
  }

  /// A production change that fails this test: the Up Arrow is not a key of
  /// Select Previous Option.
  @Test func theUpArrowRunsSelectPreviousChoice() {
    let bed = Bed(answer: "green")

    #expect(bed.system.registry.performKey(StandardChords.up.asSequence, mode: .cua, at: bed.path))

    #expect(bed.answer == "red")
  }

  /// A production change that fails this test: Space is no key of Press at
  /// the scope of the group, so a focused radio group with no selected
  /// option does nothing on Space.
  @Test func spaceWithNoAnswerPressesTheFirstOption() {
    let bed = Bed(answer: nil)

    #expect(bed.system.registry.performKey(KeyChord.space.asSequence, mode: .cua, at: bed.path))

    #expect(bed.answer == "red")
  }

  /// A production change that fails this test: Press moves the selection of
  /// a group that has a selected option, which a Space on a focused radio
  /// button does not do.
  @Test func spaceWithAnAnswerKeepsTheSelectedOption() {
    let bed = Bed(answer: "green")

    #expect(bed.system.registry.performKey(KeyChord.space.asSequence, mode: .cua, at: bed.path))

    #expect(bed.answer == "green")
  }

  /// A production change that fails this test: a deregister keeps Press of
  /// the group, so Space on a group that is gone still selects.
  @Test func aDeregisterRemovesPressOfTheGroup() {
    let bed = Bed(answer: nil)

    ElicitationChoiceRegistration.deregister(at: bed.path, from: &bed.system.registry)

    #expect(!bed.perform(.press))
    #expect(bed.answer == nil)
  }

  /// A production change that fails this test: a deregister keeps a command
  /// of the group, so the arrows of a group that is gone still select.
  @Test func aDeregisterRemovesTheCommandsOfTheGroup() {
    let bed = Bed(answer: "red")

    ElicitationChoiceRegistration.deregister(at: bed.path, from: &bed.system.registry)

    #expect(!bed.perform(.selectNextChoice))
    #expect(bed.answer == "red")
  }
}
