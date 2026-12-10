import EditorCommandsUI
import FoundationModelsACP
import SwiftUI

/// The values that ``PromptInputView`` gives to its editor (plan.md §7).
///
/// ``EditorKitPromptEditor`` and each custom editor get the same context. An
/// editor shows ``text`` and shows ``placeholder`` while the text is empty.
/// A completion source reads ``commands``.
///
/// The keys of the composer are bindings of the keymap to the commands of
/// the composer (``ComposerCommandRegistration``): Return is Send Message,
/// Command-Return is Send Now, and Command-Period is Stop. Thus
/// ``EditorKitPromptEditor`` calls no closure of the context for a key. A
/// custom editor that has a control of its own, such as a send button, calls
/// ``onSubmit``, ``onSendNow`` or ``onCancel``: each one runs its command.
public struct PromptEditorContext {
  /// A closure that submits the prompt.
  public typealias Submit = @MainActor () -> Void

  /// The text of the prompt.
  public let text: Binding<AttributedString>

  /// The text that the editor shows while the prompt is empty.
  public let placeholder: String

  /// The closure that submits the prompt.
  ///
  /// ``PromptInputView`` gives a closure that runs Send Message
  /// (``AgentCommandVerb/send``). The command sends the text to the agent at
  /// once, also while the agent runs and while an earlier prompt is open,
  /// and clears the text. It does nothing while the text is blank.
  public let onSubmit: Submit

  /// The closure that sends the prompt at once ("send now").
  ///
  /// ``PromptInputView`` gives a closure that runs Send Now
  /// (``AgentCommandVerb/sendNow``). The command sends the text to the agent
  /// while a turn runs, and clears the text. It does nothing while the text
  /// is blank or while no turn runs.
  public let onSendNow: Submit

  /// The closure that cancels the work of the session, or `nil` while the
  /// user cannot cancel.
  ///
  /// ``PromptInputView`` gives a closure that runs Stop
  /// (``AgentCommandVerb/cancel``) while the agent runs, while it requires
  /// action, and while it is idle with a pending permission request or a
  /// pending elicitation: the rule of Stop (``AgentCommandTarget/canCancel(_:)``).
  /// The text does not change.
  public let onCancel: Submit?

  /// The slash commands of the session, for the slash completion source.
  ///
  /// The value is `SessionModel.availableCommands`. `nil` tells that the
  /// agent did not report its commands, and `[]` tells that the agent
  /// reported no command (``SlashCommandSource``).
  public let commands: [AvailableCommand]?

  /// The texts that the composer asks the editor to insert at the caret,
  /// for example the `@` of ``AgentCommandVerb/insertMention``, or `nil`
  /// when the composer asks for none. ``EditorKitPromptEditor`` reads them.
  var insertions: PromptInsertions?

  /// The link through which the composer reads the newest text of the
  /// editor before a send, or `nil` for none. ``EditorKitPromptEditor``
  /// connects it.
  var link: PromptEditorLink?

  /// Makes an editor context.
  ///
  /// - Parameters:
  ///   - text: The text of the prompt.
  ///   - placeholder: The text that the editor shows while the prompt is
  ///     empty.
  ///   - onSubmit: The closure that submits the prompt.
  ///   - onSendNow: The closure that sends the prompt at once. The default
  ///     is `onSubmit`.
  ///   - onCancel: The closure that cancels the work of the session, or
  ///     `nil` while the user cannot cancel.
  ///   - commands: The slash commands of the session, or `nil` when the
  ///     agent did not report its commands.
  public init(
    text: Binding<AttributedString>,
    placeholder: String,
    onSubmit: @escaping Submit,
    onSendNow: Submit? = nil,
    onCancel: Submit? = nil,
    commands: [AvailableCommand]? = nil
  ) {
    self.text = text
    self.placeholder = placeholder
    self.onSubmit = onSubmit
    self.onSendNow = onSendNow ?? onSubmit
    self.onCancel = onCancel
    self.commands = commands
  }
}

/// The submit action of the nearest ``PromptInputView``.
///
/// ``PromptInputView`` puts this value in the environment of its editor and
/// its accessory. A custom accessory reads it from
/// ``SwiftUI/EnvironmentValues/promptSubmitAction`` and calls it as a
/// function, as ``DefaultPromptAccessory`` does.
public struct PromptSubmitAction {
  /// Whether a call submits the prompt. The value is `false` while the text
  /// is blank.
  public let isEnabled: Bool

  /// The closure that submits the prompt.
  private let action: PromptEditorContext.Submit

  /// Makes a submit action.
  ///
  /// - Parameters:
  ///   - isEnabled: Whether a call submits the prompt.
  ///   - action: The closure that submits the prompt.
  public init(isEnabled: Bool, action: @escaping PromptEditorContext.Submit) {
    self.isEnabled = isEnabled
    self.action = action
  }

  /// Submits the prompt when ``isEnabled`` is `true`.
  public func callAsFunction() {
    guard isEnabled else { return }
    action()
  }
}

extension EnvironmentValues {
  /// The submit action of the nearest ``PromptInputView``.
  ///
  /// The default is disabled and does nothing.
  @Entry public var promptSubmitAction = PromptSubmitAction(isEnabled: false) {}

  /// The stop action of the nearest ``PromptInputView``: it runs Stop
  /// (``AgentCommandVerb/cancel``) through the commands of the composer. The
  /// Stop button of ``DefaultPromptAccessory`` calls it.
  ///
  /// The default is disabled and does nothing.
  @Entry public var promptStopAction = PromptSubmitAction(isEnabled: false) {}

  /// The text of the nearest ``PromptInputView``: the same binding as
  /// ``PromptEditorContext/text``.
  ///
  /// ``PromptInputView`` puts this value in the environment of its editor and
  /// its accessory. ``SuggestionsView`` and ``SpeechInputButton`` write the
  /// composer text through it. The value is `nil` outside a composer.
  @Entry public var promptText: Binding<AttributedString>? = nil

  /// The follow-up prompts that ``DefaultPromptAccessory`` shows in a
  /// ``SuggestionsView``.
  ///
  /// The default is empty, and an empty list hides the view. Set the value
  /// with ``SwiftUI/View/promptSuggestions(_:)``.
  @Entry public var promptSuggestions: [String] = []
}

/// What the composer did with one submit or one Shift-Return press.
///
/// The composer reports each outcome through
/// ``SwiftUI/EnvironmentValues/promptSubmitReport``. A test reads the report
/// to learn that the composer handled a key, and that it started no prompt.
enum PromptSubmitOutcome: Equatable {
  /// The composer started a prompt.
  case sent

  /// The composer started no prompt, for example because the text is blank.
  case notSent

  /// The submit hook of the host took the prompt
  /// (``ComposerSubmitResult/consumed``). The composer cleared the text and
  /// started no prompt.
  case consumed

  /// The press held Shift, so the editor inserted a newline and the composer
  /// did not submit.
  case newline
}

extension EnvironmentValues {
  /// The ``ObservationReport`` that gets each ``PromptSubmitOutcome`` of the
  /// nearest ``PromptInputView`` and its ``EditorKitPromptEditor``, or `nil`.
  ///
  /// The composer calls the report in the same step as the submit decision.
  @Entry var promptSubmitReport: ObservationReport<PromptSubmitOutcome>? = nil
}

extension View {
  /// Sets the follow-up prompts that ``DefaultPromptAccessory`` shows for
  /// this view and each view in it.
  ///
  /// Give the prompts for the empty state, or the follow-ups after the agent
  /// stops.
  ///
  /// - Parameter suggestions: The prompts to show. An empty list hides the
  ///   ``SuggestionsView``.
  /// - Returns: A view that gives `suggestions` to its subtree.
  public func promptSuggestions(_ suggestions: [String]) -> some View {
    environment(\.promptSuggestions, suggestions)
  }
}

/// The texts that a composer asks its editor to insert at the caret
/// (``AgentCommandVerb/insertMention``).
///
/// The composer adds a request, and the editor takes each request one time.
/// The editor observes ``count``, so a new request updates the editor.
@MainActor @Observable final class PromptInsertions {
  /// The number of requests so far.
  private(set) var count = 0

  /// The requests that the editor did not take yet, in order.
  @ObservationIgnored private var pending: [String] = []

  /// Asks the editor to insert `text` at the caret.
  ///
  /// - Parameter text: The text to insert.
  func request(_ text: String) {
    pending.append(text)
    count += 1
  }

  /// Takes the requests that the editor did not take yet.
  ///
  /// - Returns: The texts, in request order.
  func take() -> [String] {
    defer { pending = [] }
    return pending
  }
}

/// The link from a composer to the newest text of its editor.
///
/// The editor gives each committed edit to ``PromptEditorContext/text`` a
/// little later than the edit (EditorKit delivers the commits in a stream).
/// A command of the composer can run between the edit and its commit, for
/// example Send Message on a Return right after a keystroke. So the command
/// reads the newest text of the editor through the link: it asks if the
/// text has a message (``plainText``), gives the text of the editor to the
/// prompt before the send (``push()``), and gives the cleared prompt back to
/// the editor at once after the send (``pull()``), so that a commit that the
/// stream still holds cannot give the sent text back to the prompt.
///
/// A custom editor does not connect the link. The composer then reads
/// ``PromptEditorContext/text`` only.
@MainActor final class PromptEditorLink {
  /// The closures of the connected editor.
  private struct Editor {
    /// The identity of the editor view that connected.
    let owner: ObjectIdentifier
    /// Reads the plain text of the editor.
    let text: @MainActor () -> String
    /// Gives the text of the editor to the prompt.
    let push: @MainActor () -> Void
    /// Gives the text of the prompt to the editor.
    let pull: @MainActor () -> Void
  }

  /// The connected editor, or `nil` while no editor is connected.
  private var editor: Editor?

  /// Connects the editor, or the newest view value of the editor.
  ///
  /// A connection replaces the connection of another editor, such as the
  /// editor that a host builder shows in place of an old one.
  ///
  /// - Parameters:
  ///   - owner: The identity of the editor view that connects.
  ///   - text: Reads the plain text of the editor.
  ///   - push: Gives the text of the editor to the prompt.
  ///   - pull: Gives the text of the prompt to the editor.
  func connect(
    owner: ObjectIdentifier, text: @escaping @MainActor () -> String, push: @escaping @MainActor () -> Void,
    pull: @escaping @MainActor () -> Void
  ) {
    editor = Editor(owner: owner, text: text, push: push, pull: pull)
  }

  /// Disconnects the editor of `owner`, when it goes away (card ^czkyymx).
  ///
  /// The composer then reads ``PromptEditorContext/text`` only, and not the
  /// model of an editor that is gone. The call does nothing while another
  /// editor holds the connection, so an old editor that goes away after a
  /// new editor connected keeps the new connection.
  ///
  /// - Parameter owner: The identity of the editor view that goes away.
  func disconnect(owner: ObjectIdentifier) {
    guard editor?.owner == owner else { return }
    editor = nil
  }

  /// The plain text of the editor, or `nil` while no editor is connected.
  var plainText: String? {
    editor?.text()
  }

  /// Gives the text of the editor to the prompt.
  func push() {
    editor?.push()
  }

  /// Gives the text of the prompt to the editor.
  func pull() {
    editor?.pull()
  }
}
