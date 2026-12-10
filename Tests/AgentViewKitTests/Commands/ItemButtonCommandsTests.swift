@testable import AgentViewKit
import EditorCommands
import Foundation
import Testing

/// Tests for the commands that the buttons of an item run (card
/// ^y9b0k3f): Show Reasoning / Hide Reasoning, Use Suggestion, Start
/// Dictation / Stop Dictation, Open Privacy Settings…, Retry Message and
/// Edit Message.
///
/// Each test registers one definition at the path of the scope of its
/// button, and runs the command by id with no key and no button, as a menu
/// row or the palette runs it. No test shows a window or waits.
@MainActor struct ItemButtonCommandsTests {
  /// A flag that a command reads and a block writes.
  final class Flag {
    /// The value.
    var isOn = false
  }

  /// The path of the scope of a thought row.
  static let thought = FocusPath.root(FocusSegment(kind: AgentScopeKind.thought, id: "thought-1"))

  /// The path of the scope of a control, such as a suggestion chip or the
  /// microphone button.
  static let control = FocusPath.root(AgentScopeKind.control("control-1"))

  /// The path of the scope of a message row.
  static let message = FocusPath.root(AgentScopeKind.message(rowKey: "message-1"))

  /// The text of a suggestion.
  static let suggestion = "Explain this code"

  /// A registry with `definition` at `path`.
  ///
  /// - Parameters:
  ///   - definition: The definition.
  ///   - path: The path of the scope.
  /// - Returns: The registry.
  static func registry(with definition: CommandDefinition, at path: FocusPath) -> CommandRegistry {
    var registry = CommandRegistry()
    // The `.commandScope` of the item gives its scope node in a view; the
    // registry of the test writes it.
    registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    registry.register(definition, at: path)
    return registry
  }

  /// The title of the row of `id` at `path`, as the menus and the palette
  /// show it.
  ///
  /// - Parameters:
  ///   - id: The command id.
  ///   - path: The invocation path.
  ///   - registry: The registry.
  /// - Returns: The title.
  /// - Throws: An error when the registry has no row of `id` at `path`.
  static func title(of id: CommandID, at path: FocusPath, in registry: CommandRegistry) throws -> String {
    try #require(registry.eligible(path: path).first { $0.id == id }).title
  }

  // MARK: - Show Reasoning / Hide Reasoning

  @Test func toggleReasoningOpensAClosedBlock() {
    let expanded = Flag()
    let registry = Self.registry(
      with: .toggleReasoning(isExpanded: { expanded.isOn }) { expanded.isOn.toggle() }, at: Self.thought)

    _ = registry.perform(.toggleReasoning, at: Self.thought)

    #expect(expanded.isOn)
  }

  @Test func theTitleOfAClosedBlockIsShowReasoning() throws {
    let registry = Self.registry(with: .toggleReasoning(isExpanded: { false }) {}, at: Self.thought)

    #expect(try Self.title(of: .toggleReasoning, at: Self.thought, in: registry) == "Show Reasoning")
  }

  @Test func theTitleOfAnOpenBlockIsHideReasoning() throws {
    let registry = Self.registry(with: .toggleReasoning(isExpanded: { true }) {}, at: Self.thought)

    #expect(try Self.title(of: .toggleReasoning, at: Self.thought, in: registry) == "Hide Reasoning")
  }

  // MARK: - Use Suggestion

  @Test func useSuggestionGivesTheSuggestionToTheComposer() {
    var used: [String] = []
    let registry = Self.registry(with: .useSuggestion(Self.suggestion) { used.append($0) }, at: Self.control)

    _ = registry.perform(.useSuggestion, at: Self.control)

    #expect(used == [Self.suggestion])
  }

  @Test func theButtonOfUseSuggestionShowsTheSuggestion() throws {
    let definition = CommandDefinition.useSuggestion(Self.suggestion) { _ in }

    #expect(CommandTestSupport.staticText(of: try #require(definition.buttonTitle)) == Self.suggestion)
  }

  // MARK: - Start Dictation / Stop Dictation

  @Test func toggleDictationRunsTheToggleOfTheButton() {
    let toggles = CallCounter()
    let registry = Self.registry(
      with: .toggleDictation(isRecording: { false }, isAvailable: { true }) { toggles.count += 1 }, at: Self.control)

    _ = registry.perform(.toggleDictation, at: Self.control)

    #expect(toggles.count == 1)
  }

  @Test func theTitleWhileNoSessionRunsIsStartDictation() throws {
    let registry = Self.registry(
      with: .toggleDictation(isRecording: { false }, isAvailable: { true }) {}, at: Self.control)

    #expect(try Self.title(of: .toggleDictation, at: Self.control, in: registry) == "Start Dictation")
  }

  @Test func theTitleWhileASessionRunsIsStopDictation() throws {
    let registry = Self.registry(
      with: .toggleDictation(isRecording: { true }, isAvailable: { true }) {}, at: Self.control)

    #expect(try Self.title(of: .toggleDictation, at: Self.control, in: registry) == "Stop Dictation")
  }

  /// A production change that fails this test: Start Dictation stays
  /// available after the person denied the permission.
  @Test func toggleDictationIsNotAvailableWhileDictationIsDenied() throws {
    let registry = Self.registry(
      with: .toggleDictation(isRecording: { false }, isAvailable: { false }) {}, at: Self.control)

    let availability = try CommandTestSupport.availability(of: .toggleDictation, at: Self.control, in: registry)

    #expect(!availability.isAvailable)
  }

  // MARK: - Open Privacy Settings…

  @Test func openPrivacySettingsOpensThePrivacySettingsOfSpeechRecognition() {
    var opened: [URL] = []
    let registry = Self.registry(
      with: .openPrivacySettings(isAvailable: { true }) { opened.append($0) }, at: Self.control)

    _ = registry.perform(.openPrivacySettings, at: Self.control)

    #expect(opened == [DictationCommands.speechRecognitionSettings])
  }

  @Test func openPrivacySettingsIsNotAvailableWhileDictationIsAllowed() throws {
    let registry = Self.registry(with: .openPrivacySettings(isAvailable: { false }) { _ in }, at: Self.control)

    let availability = try CommandTestSupport.availability(of: .openPrivacySettings, at: Self.control, in: registry)

    #expect(!availability.isAvailable)
  }

  // MARK: - Retry Message and Edit Message

  @Test func retryMessageRunsTheRetryOfTheRow() {
    let retries = CallCounter()
    let registry = Self.registry(with: .retryMessage(isAvailable: { true }) { retries.count += 1 }, at: Self.message)

    _ = registry.perform(.retryMessage, at: Self.message)

    #expect(retries.count == 1)
  }

  @Test func editMessageRunsTheEditOfTheRow() {
    let edits = CallCounter()
    let registry = Self.registry(with: .editMessage(isAvailable: { true }) { edits.count += 1 }, at: Self.message)

    _ = registry.perform(.editMessage, at: Self.message)

    #expect(edits.count == 1)
  }

  /// A production change that fails this test: the Copy button of a
  /// message runs its own block and not Copy Message.
  @Test func theCopyButtonOfAMessageIsCopyMessage() {
    #expect(MessageActions.Action.copy.verb == .copyMessage)
  }

  // MARK: - The scope of a button

  @Test func aButtonBindsItsCommandsInItsOwnScope() {
    #expect(OwnScopeCommands.isOwn(Self.control, segment: AgentScopeKind.control("control-1")))
  }

  /// A production change that fails this test: a button binds its commands
  /// at the scope of another item, where two buttons would bind one id.
  @Test func aButtonBindsNothingInTheScopeOfAnotherItem() {
    #expect(!OwnScopeCommands.isOwn(Self.message, segment: AgentScopeKind.control("control-1")))
  }
}
