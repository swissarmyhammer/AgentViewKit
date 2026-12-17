import EditorCommandsUI
import EditorStyle
import FoundationModelsACPClient
import SwiftUI

/// The composer of a thread (plan.md §7, §9 D).
///
/// The view shows a field and an accessory row in one `GlassEffectContainer`
/// (D110 (c)). In the composer slot of an ``AgentThreadView``, the composer
/// makes no container of its own: it is in the one container of the floating
/// controls of the thread, with the scroll-to-bottom pill. The field holds
/// the attachment chips and the editor, and it is on the floating glass of
/// the kit (`.floatingGlass(id:)`).
/// The accessory row is below the field and not on that glass, so its glass
/// buttons are not glass on glass. A menu of the editor, for example the
/// completion list of ``EditorKitPromptEditor``, shows above the field on its
/// own floating glass, in the same container. The field glass and the menu
/// glass each have a ``FloatingGlassID`` in the glass namespace of the
/// container, so the menu morphs when it shows and hides (D113 answer 2). The
/// composer adds no animation of its own, so while Reduce Motion is on no
/// glass shape morphs (plan.md §6).
///
/// The editor takes the height of its text, and the field bounds it: a
/// longer prompt scrolls inside the field, so the transcript above the
/// composer stays in view (`editorHeightBound`).
///
/// The editor and the accessory are slots. The short initializer uses
/// ``EditorKitPromptEditor`` and ``DefaultPromptAccessory``:
///
/// ```swift
/// PromptInputView(text: $draft) { scrollToBottom() }
/// ```
///
/// The composer reads the session model of the environment
/// (``SwiftUI/EnvironmentValues/sessionModel``) and calls its methods
/// directly (plan.md §3.2 "Prompt helper", §3.8 "Composer"). A submit sends
/// the text as `session/prompt` with `SessionModel.prompt(_:meta:)`, clears
/// the text, and then calls `onSubmit`. A consume of the submit hook does not
/// call `onSubmit`. A submit does nothing while the text is blank, or while
/// the environment has no session model.
///
/// The editor shows the placeholder "Message the agent" while the prompt is
/// empty. In a read-only thread with the composer of the host
/// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``), the editor shows
/// the placeholder of the host, and each submit goes to the host.
///
/// The composer has a list of attachments. While the list is not empty, an
/// ``AttachmentChips`` row shows above the editor. A dropped file, a dropped
/// image, and a pasted image go into the list
/// (``SwiftUI/View/attachmentDropDestination(_:)``). A submit sends the
/// files of the list, then the files that the text links to, each file one
/// time, and clears the list. When the host gives no `attachments` binding,
/// the composer keeps the list itself.
///
/// Each submit sends the text at once, also while the agent runs and while
/// an earlier prompt is open. The composer keeps no queue and does not wait
/// for the end of the work of a prompt. In ACP v2 the agent accepts a
/// `session/prompt` at once, and the agent decides how to handle a message
/// that comes while it runs.
///
/// Each action of the composer is a command, and each key is a binding of
/// the keymap to a command (``ComposerCommandRegistration``). The composer
/// registers its commands at the scope of its editor:
///
/// - Send Message (``AgentCommandVerb/send``) is the default action of the
///   composer: Return in the editor runs it while the text is not blank.
/// - Send Now (``AgentCommandVerb/sendNow``) runs on Command-Return while a
///   turn runs. While no turn runs, Command-Return is Send Message.
/// - Stop (``AgentCommandVerb/cancel``) runs on Command-Period. It cancels
///   the work of the session while the agent runs, while it requires
///   action, and while it is idle with a pending permission request or a
///   pending elicitation.
/// - Leave Composer (``AgentCommandVerb/leaveComposer``) runs on Esc in the
///   editor: it moves the focus out of the composer, and the draft stays.
///   Esc is Stop only outside a text input (D137).
///
/// Shift-Return inserts a new line.
///
/// The model shows the user message at once
/// with the send state `pending`, so the composer adds no row of its own.
/// Stop and the Stop button send `session/cancel` with
/// `SessionModel.cancel(meta:)`. The composer reads `agentState` and the
/// pending requests only to show the Stop control. The editor
/// gets `SessionModel.availableCommands` as ``PromptEditorContext/commands``.
/// With no session model, the editor gets `nil`: no command menu. While
/// `SessionModel.isClosed` is true, the composer is disabled and a submit
/// sends nothing (plan.md §3.8 "Closed thread"). The composer reads
/// `isClosed` directly and keeps no copy.
///
/// The blocks of a prompt and the attachment chips follow the prompt
/// capabilities of the connection model of the environment
/// (``SwiftUI/EnvironmentValues/connectionModel``). The composer reads
/// `ConnectionModel.agentCapabilities` at the time of each submit and each
/// draw, and keeps no copy. An image goes out only when the agent advertises
/// `image`; else its chip shows the "not accepted" mark and the prompt does
/// not carry it. A file goes out as an embedded resource when the agent
/// advertises `embeddedContext`, else as a resource link. In the composer
/// slot of an ``AgentThreadView``, the thread view gives both models to the
/// composer, and the composer is in the focus scope of the thread. Out of a
/// thread view, give both models to the composer in the environment, and put
/// the composer, the thread view and the ``RequestDeck`` in one
/// ``SwiftUI/View/accessibilityFocusScope()``. The ``RequestDeck``
/// documentation shows the full example.
///
/// In an agent command scope (``SwiftUI/View/agentCommandScope(session:)``),
/// the commands act on the target of that scope, so the scope can also
/// submit the composer and focus its editor
/// (``AgentCommandVerb/focusComposer``). With no agent command scope, the
/// composer makes a scope of its own (``AgentScopeKind/composer``), with a
/// target of its own for its four commands. When no ancestor installs a
/// command system, that scope uses a private system.
public struct PromptInputView<Editor: View, Accessory: View>: View {
  /// The text of the prompt.
  @Binding var text: AttributedString

  /// The attachments of the host, or `nil` when the composer keeps them.
  let hostAttachments: Binding<[Attachment]>?

  /// The attachments while the host gives no binding.
  @State private var ownAttachments: [Attachment] = []

  /// The host closure that runs after each send. It does not run after a
  /// cancel or a consume of the submit hook, because these do not change the
  /// transcript.
  let onSubmit: PromptEditorContext.Submit

  /// The builder of the editor.
  let editor: (PromptEditorContext) -> Editor

  /// The builder of the accessory row.
  let accessory: () -> Accessory

  @Environment(\.sessionModel) private var session
  @Environment(\.connectionModel) private var connection
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.agentCommandTarget) private var commandTarget
  @Environment(\.promptSubmitReport) private var reportSubmit
  @Environment(\.composerSubmitHook) private var submitHook
  @Environment(\.promptFileRoot) private var fileRoot
  @Environment(\.isEnabled) private var isEnabled
  /// The pasteboard that Paste as Attachment reads, when it is an
  /// `NSPasteboard`.
  @Environment(\.pasteboard) private var pasteboard
  /// How Attach Files… asks the person for files.
  @Environment(\.composerFileChooser) private var fileChooser
  /// The placeholder of the host (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``),
  /// or `nil`.
  @Environment(\.promptPlaceholder) private var hostPlaceholder
  /// Whether the composer waits for the submit hook of the host.
  @State private var isSubmitting = false
  /// The undo of the remove buttons of the attachment chips. The state keeps
  /// it while the composer stays, so its entries stay on the window undo
  /// stack for that time.
  @State private var attachmentUndo = AttachmentRemovalUndo()
  /// The texts that the composer asks the editor to insert at the caret.
  @State private var insertions = PromptInsertions()

  /// The scale of the bound of the editor, whose text is in the display font.
  @ThemeFontScale(.display) private var editorFontScale

  /// The report that gets the method of the cancel that Stop starts with no
  /// agent command scope, or `nil`.
  @Environment(\.requestStartReport) private var reportRequestStart

  /// The command system of an ancestor, or `nil`.
  @Environment(\.commandSystem) private var ambientSystem

  /// The target of the commands of the composer while no agent command
  /// scope gives one.
  @State private var ownTarget = AgentCommandTarget()

  /// The command system of the own scope while no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  /// The link to the newest text of the editor.
  @State private var editorLink = PromptEditorLink()

  /// Makes a composer with a custom editor and a custom accessory row.
  ///
  /// - Parameters:
  ///   - text: The text of the prompt.
  ///   - attachments: The files to send with the next prompt, or `nil` to
  ///     let the composer keep them.
  ///   - onSubmit: The host closure that runs after each send. It does not
  ///     run after a cancel or a consume of the submit hook.
  ///   - editor: The builder of the editor. It gets the context of the
  ///     composer.
  ///   - accessory: The builder of the accessory row. The row reads the
  ///     submit action from ``SwiftUI/EnvironmentValues/promptSubmitAction``.
  public init(
    text: Binding<AttributedString>,
    attachments: Binding<[Attachment]>? = nil,
    onSubmit: @escaping PromptEditorContext.Submit,
    @ViewBuilder editor: @escaping (PromptEditorContext) -> Editor,
    @ViewBuilder accessory: @escaping () -> Accessory
  ) {
    _text = text
    hostAttachments = attachments
    self.onSubmit = onSubmit
    self.editor = editor
    self.accessory = accessory
  }

  /// The corners of the editor slot, inside the field: one step of the
  /// radius scale under the large corners of the field glass, as the field
  /// pads the editor.
  static var editorCorners: AgentControlCorners { .surface(.medium) }

  /// The most height of the editor slot: the bound of `.boundedHeight()` of
  /// the style of the environment (`EditorStyle.previewHeight`), scaled with
  /// the display font of the editor.
  ///
  /// An editor of the kit has no height bound of its own: it takes the height
  /// of its text (EditorKit `style.md`, "A multiline field fits its
  /// content"). The composer is the host of the editor, and it floats over
  /// the transcript of the thread, outside any scroll view. So the composer
  /// bounds the editor (`.boundedHeight(_:)` of EditorStyle): a longer prompt
  /// scrolls in the bound, with the line of the caret in view, and leaves
  /// the transcript in view above the composer.
  private var editorHeightBound: CGFloat {
    editorStyle.previewHeight * editorFontScale
  }

  /// The placeholder of the kit: the text that the editor shows while the
  /// prompt is empty, when the host gave no placeholder.
  static var placeholder: String {
    String(localized: "Message the agent", bundle: .module)
  }

  /// The text that the editor shows while the prompt is empty: the
  /// placeholder of the host, or the placeholder of the kit.
  ///
  /// - Parameter host: The placeholder of the host in the environment, or
  ///   `nil`.
  /// - Returns: The placeholder of the host, or ``placeholder`` when the host
  ///   gave none.
  static func placeholder(host: String?) -> String {
    host ?? placeholder
  }

  /// The text that a submit sends, or `nil` when the text is blank.
  ///
  /// - Parameter text: The text of the prompt.
  /// - Returns: The plain text, or `nil` when it has only white space.
  static func message(from text: AttributedString) -> String? {
    let message = String(text.characters)
    let isBlank = message.allSatisfy(\.isWhitespace)
    return isBlank ? nil : message
  }

  /// Tells if the editor gets the cancel closure of Stop
  /// (``PromptEditorContext/onCancel``) for `session`.
  ///
  /// The closure reads the one cancel rule of the kit,
  /// ``AgentCommandTarget/canCancel(_:)``, which is also the rule of
  /// ``AgentCommandVerb/cancel``.
  ///
  /// - Parameter session: The session model of the environment, or `nil`.
  /// - Returns: `true` when the editor gets the closure. `false` when there
  ///   is no session model.
  static func offersCancel(in session: SessionModel?) -> Bool {
    session.map { AgentCommandTarget.canCancel($0) } ?? false
  }

  /// The target of the commands of the composer: the target of the agent
  /// command scope, or the own target of the composer.
  private var target: AgentCommandTarget {
    commandTarget ?? ownTarget
  }

  /// The plain text that a submit sends: the newest text of the editor, or
  /// the text of the prompt when no editor connected the link.
  private var newestText: AttributedString {
    editorLink.plainText.map { AttributedString($0) } ?? text
  }

  /// The attachments of the host, or the attachments that the composer keeps.
  private var attachments: Binding<[Attachment]> {
    hostAttachments
      ?? Binding(get: { ownAttachments }, set: { ownAttachments = $0 })
  }

  /// Whether a submit sends the text now: the text is not blank, and the
  /// environment has a session model that is not closed.
  private var canSubmit: Bool {
    !isSubmitting && Self.message(from: newestText) != nil && session?.isClosed == false
  }

  /// Whether the session model of the environment is closed, so the composer
  /// sends nothing (plan.md §3.8 "Closed thread"). The value reads
  /// `SessionModel.isClosed` directly.
  private var isSessionClosed: Bool {
    session?.isClosed == true
  }

  public var body: some View {
    if commandTarget == nil {
      // No agent command scope gives the commands of the composer, so the
      // composer makes a scope of its own for them.
      composer
        .commandScope(segment: AgentScopeKind.composerSegment)
        .commandSystem(ambientSystem ?? standaloneSystem)
    } else {
      composer
    }
  }

  /// The field and the accessory row of the composer, in one glass
  /// container.
  ///
  /// The field, the menu of the editor and the accessory are siblings in one
  /// container. Only the field and the menu are on glass, so the glass
  /// buttons of the accessory are not glass on glass, and the container
  /// blends their shapes (D110 (c)). In the floating controls of a thread
  /// view, the composer uses the container of the thread.
  private var composer: some View {
    let context = editorContext
    return FloatingGlassContainer(spacing: editorStyle.spacing.s) {
      // The field and the accessory are controls, so the stack keeps the
      // control spacing of EditorKit between them (EditorKit `style.md`,
      // rule 10).
      ControlStack(alignment: .leading) {
        field(context)
          .disabled(isSubmitting)
        accessory()
      }
    }
    .disabled(isSessionClosed)
    .environment(\.promptSubmitInProgress, isSubmitting)
    .attachmentDropDestination(attachments)
    .environment(
      \.promptSubmitAction, PromptSubmitAction(isEnabled: canSubmit, action: submitCommand))
    .environment(
      \.promptStopAction, PromptSubmitAction(isEnabled: Self.offersCancel(in: session), action: stopCommand))
    .environment(\.promptText, $text)
    .environment(\.attachmentRemovalUndo, attachmentUndo)
    .onChange(of: refusesAttachmentUndo, initial: true) { _, refuses in
      attachmentUndo.isRefusing = refuses
    }
  }

  /// Whether ⌘Z and ⇧⌘Z leave the attachment list as it is: the composer is
  /// disabled, waits for the submit hook, or has a closed session. The remove
  /// buttons do not work then, so their undo does not work either.
  private var refusesAttachmentUndo: Bool {
    !isEnabled || isSubmitting || isSessionClosed
  }

  /// The context that the editor gets: the text, the closures that run Send
  /// Message, Send Now and Stop, the slash commands, the insert requests and
  /// the link to the newest text of the editor.
  private var editorContext: PromptEditorContext {
    var context = PromptEditorContext(
      text: $text, placeholder: Self.placeholder(host: hostPlaceholder), onSubmit: submitCommand,
      onSendNow: sendNowCommand, onCancel: Self.offersCancel(in: session) ? stopCommand : nil,
      commands: session?.availableCommands)
    context.insertions = insertions
    context.link = editorLink
    return context
  }

  /// The field of the composer: the attachment chips and the editor, on the
  /// floating glass of the kit.
  ///
  /// - Parameter context: The context that the editor gets.
  /// - Returns: The field on its surface.
  private func field(_ context: PromptEditorContext) -> some View {
    ControlStack(alignment: .leading) {
      if !attachments.wrappedValue.isEmpty {
        AttachmentChips(attachments: attachments)
      }
      editor(context)
        // The editor takes the height of its text; a longer prompt scrolls in
        // this bound.
        .boundedHeight(editorHeightBound)
        // A resolved request moves the VoiceOver focus back to the editor
        // (`RequestDeck`).
        .accessibilityFocusTarget(EditorKitPromptEditor.identifier)
        // The probe registers the commands of the composer at the scope of
        // the editor, and gives the composer to their target.
        .background {
          ComposerCommandProbe(
            target: target, ownScope: ownScope, canSubmit: { canSubmit }, submit: submit, load: load,
            insert: insertions.request, attachments: composerAttachments)
        }
        // The editor is a jump target of its own. A landed jump focuses its
        // text view, the same view that the focus probe above focuses for
        // the Move Focus to Composer command. A host scope around the composer is
        // the jump target of the editor in its place.
        .agentControlScope(EditorKitPromptEditor.identifier, corners: Self.editorCorners, yieldsToHostScope: true)
        // An EditorKit editor is bare (EditorKit `style.md`, rule 10): its
        // text has no inset of its own (EditorKit ^zycpt0j). The field gives
        // the editor the control spacing of EditorKit at its sides, so the
        // text stands in from the chips and the edge of the glass.
        .editorControlSpacing(.horizontal)
    }
    .modifier(PromptFieldSurface())
    // The menu of the editor is after the field surface, so it is a sibling
    // glass of the field glass in the container, not glass on glass.
    .overlayPreferenceValue(PromptEditorMenuKey.self, alignment: .topLeading) { menu in
      if let menu {
        PromptEditorMenuLayer(menu: menu)
      }
    }
  }

  /// The attachment list of the composer for Attach Files… and Paste as
  /// Attachment: the pasteboard of the environment, or the general
  /// pasteboard when that one is no `NSPasteboard`, the file chooser of the
  /// environment (an open panel), and the add of a drop, which takes the
  /// undo entries of the remove buttons of the added files off the window
  /// undo stack.
  private var composerAttachments: ComposerAttachments {
    let attachments = attachments
    let undo = attachmentUndo
    return ComposerAttachments(
      pasteboard: pasteboard as? NSPasteboard ?? .general, chooseFiles: fileChooser.choose,
      add: { drops in undo.add(drops, to: &attachments.wrappedValue) })
  }

  /// The values of the own target of the composer, while no agent command
  /// scope gives a target, else `nil`.
  private var ownScope: ComposerCommandProbe.OwnScope? {
    guard commandTarget == nil else { return nil }
    return ComposerCommandProbe.OwnScope(session: session, requestStartReport: reportRequestStart)
  }

  /// Runs Send Message (``AgentCommandVerb/send``). A Send Message that
  /// does not run, such as for a blank text, reports
  /// ``PromptSubmitOutcome/notSent``.
  private func submitCommand() {
    guard target.perform(.send) else {
      reportSubmit?(.notSent)
      return
    }
  }

  /// Runs Send Now (``AgentCommandVerb/sendNow``).
  private func sendNowCommand() {
    target.perform(.sendNow)
  }

  /// Runs Stop (``AgentCommandVerb/cancel``). The text does not change.
  private func stopCommand() {
    target.perform(.cancel)
  }

  /// Sends the text, also while the agent runs. Then clears the text and
  /// calls the host closure.
  ///
  /// With a submit hook of the host (``SwiftUI/View/onComposerSubmit(_:)``),
  /// the hook runs first, while the text stays. Until it returns, the
  /// composer takes no second submit and shows that a send is in progress.
  /// A cancel of the hook sends nothing and keeps the text. A consume of the
  /// hook sends nothing and clears the text. With no hook, the text goes out
  /// at once.
  ///
  /// The prompt blocks follow the prompt capabilities of the connection
  /// model, read at the time of the send. The composer reports the outcome
  /// through ``SwiftUI/EnvironmentValues/promptSubmitReport``.
  ///
  /// - Returns: The run of the submit hook, which ends after the composer
  ///   did what the result of the hook tells, or `nil` when the submit
  ///   ended before the call returned.
  @discardableResult
  private func submit() -> Task<Void, Never>? {
    // The prompt gets the newest text of the editor first, so the send
    // reads it.
    editorLink.push()
    guard canSubmit, session != nil else {
      reportSubmit?(.notSent)
      return nil
    }
    guard let submitHook else {
      send(.send)
      return nil
    }
    let submission = ComposerSubmission(text, fileRoot: fileRoot)
    isSubmitting = true
    return Task { @MainActor in
      let result = await submitHook(submission)
      isSubmitting = false
      send(result)
    }
  }

  /// Does what the result of the hook of the host tells
  /// (``apply(_:text:attachments:removalUndo:onSubmit:start:)``). The host closure runs
  /// only after a send.
  ///
  /// - Parameter result: The result of the submit hook, or
  ///   ``ComposerSubmitResult/send``.
  private func send(_ result: ComposerSubmitResult) {
    guard let session, !session.isClosed else {
      reportSubmit?(.notSent)
      return
    }
    let outcome = Self.apply(
      result, text: $text, attachments: attachments, removalUndo: attachmentUndo, onSubmit: onSubmit
    ) { input in
      session.startPrompt(with: input, accepting: connection?.promptCapabilities, result: result)
    }
    // The editor takes the cleared text at once, so a commit that its
    // stream still holds cannot give the sent text back to the prompt.
    editorLink.pull()
    reportSubmit?(outcome)
  }

  /// Does what the result of the submit hook tells: a cancel keeps the text
  /// and the files; a send and a consume take them and clear the composer;
  /// a send then starts the prompt and calls the host closure.
  ///
  /// The clear is the same for a send and for a consume. The text binding
  /// gets the empty text, so the editor takes it as one undo entry and drops
  /// its mentions, and the draft of the session becomes empty. The undo
  /// entries of the remove buttons of the files that the prompt took leave
  /// the window undo stack (``AttachmentRemovalUndo/forget(_:)``), so an
  /// undo after the clear never puts back a file that the prompt took.
  ///
  /// Only a send calls the host closure. A consume does not change the
  /// transcript, so the host closure does not run, and the thread does not
  /// scroll.
  ///
  /// - Parameters:
  ///   - result: The result of the submit hook.
  ///   - text: The text of the prompt.
  ///   - attachments: The attachment list of the composer.
  ///   - removalUndo: The undo of the remove buttons of the attachment
  ///     chips, or `nil` for none.
  ///   - onSubmit: The host closure. It runs one time after a send.
  ///   - start: Starts the prompt of an input.
  /// - Returns: The outcome. ``PromptSubmitOutcome/notSent`` for a cancel or
  ///   a blank text, which do not change the text and the files.
  static func apply(
    _ result: ComposerSubmitResult, text: Binding<AttributedString>,
    attachments: Binding<[Attachment]>, removalUndo: AttachmentRemovalUndo?,
    onSubmit: PromptEditorContext.Submit,
    start: (UserInput) -> Void
  ) -> PromptSubmitOutcome {
    switch result.disposition {
    case .cancel:
      return .notSent
    case .send:
      guard let input = takeInput(text: text, attachments: attachments, removalUndo: removalUndo) else {
        return .notSent
      }
      start(input)
      onSubmit()
      return .sent
    case .consumed:
      guard takeInput(text: text, attachments: attachments, removalUndo: removalUndo) != nil else { return .notSent }
      return .consumed
    }
  }

  /// Replaces the text of the prompt. The attachment list does not change.
  ///
  /// - Parameter message: The new text.
  private func load(_ message: String) {
    text = AttributedString(message)
  }

  /// The files of a submit: the attachment list, then the files that the
  /// text links to.
  ///
  /// An editor marks a file reference, such as an `@file` chip of
  /// ``EditorKitPromptEditor``, with a `link` attribute that holds a file URL.
  ///
  /// - Parameters:
  ///   - attachments: The attachment list of the composer.
  ///   - text: The text of the prompt.
  /// - Returns: Each file URL one time, in list order and then in text order.
  static func attachmentURLs(_ attachments: [Attachment], in text: AttributedString) -> [URL] {
    var seen: Set<URL> = []
    let linked = text.runs.compactMap(\.link).filter(\.isFileURL)
    return (attachments.map(\.url) + linked).filter { seen.insert($0).inserted }
  }

  /// Clears the text and the attachment list, and returns them as an input.
  /// The undo entries of the remove buttons of the files of the input leave
  /// the window undo stack.
  ///
  /// - Parameters:
  ///   - text: The text of the prompt.
  ///   - attachments: The attachment list of the composer.
  ///   - removalUndo: The undo of the remove buttons of the attachment
  ///     chips, or `nil` for none.
  /// - Returns: The input, or `nil` when the text is blank. A blank text, its
  ///   attachment list and the undo stack do not change.
  private static func takeInput(
    text: Binding<AttributedString>, attachments: Binding<[Attachment]>, removalUndo: AttachmentRemovalUndo?
  ) -> UserInput? {
    guard let message = message(from: text.wrappedValue) else { return nil }
    let urls = attachmentURLs(attachments.wrappedValue, in: text.wrappedValue)
    text.wrappedValue = AttributedString()
    attachments.wrappedValue = []
    removalUndo?.forget(urls)
    return UserInput(text: message, attachments: urls)
  }
}

extension PromptInputView where Editor == EditorKitPromptEditor, Accessory == DefaultPromptAccessory {
  /// Makes a composer with the EditorKit editor (``EditorKitPromptEditor``)
  /// and the default accessory row.
  ///
  /// - Parameters:
  ///   - text: The text of the prompt.
  ///   - attachments: The files to send with the next prompt, or `nil` to
  ///     let the composer keep them.
  ///   - onSubmit: The host closure that runs after each send. It does not
  ///     run after a cancel or a consume of the submit hook.
  public init(
    text: Binding<AttributedString>,
    attachments: Binding<[Attachment]>? = nil,
    onSubmit: @escaping PromptEditorContext.Submit
  ) {
    self.init(
      text: text, attachments: attachments, onSubmit: onSubmit,
      editor: { EditorKitPromptEditor(context: $0) },
      accessory: { DefaultPromptAccessory() })
  }
}

extension PromptInputView where Accessory == DefaultPromptAccessory {
  /// Makes a composer with a custom editor and the default accessory row.
  ///
  /// Use the `editor:` label. A trailing closure with no label binds to
  /// `onSubmit`.
  ///
  /// - Parameters:
  ///   - text: The text of the prompt.
  ///   - attachments: The files to send with the next prompt, or `nil` to
  ///     let the composer keep them.
  ///   - onSubmit: The host closure that runs after each send. It does not
  ///     run after a cancel or a consume of the submit hook.
  ///   - editor: The builder of the editor. It gets the context of the
  ///     composer.
  public init(
    text: Binding<AttributedString>,
    attachments: Binding<[Attachment]>? = nil,
    onSubmit: @escaping PromptEditorContext.Submit,
    @ViewBuilder editor: @escaping (PromptEditorContext) -> Editor
  ) {
    self.init(
      text: text, attachments: attachments, onSubmit: onSubmit, editor: editor,
      accessory: { DefaultPromptAccessory() })
  }
}

/// The surface of the field of ``PromptInputView``: the attachment chips and
/// the editor (D110 (c)).
///
/// The surface pads the field with the medium spacing of the style, and puts
/// it on the floating glass of the kit, with the id
/// ``FloatingGlassID/composerField``
/// (`.floatingGlass(id:)`). The accessory row of the
/// composer is not on this surface. Thus the glass buttons of the accessory
/// are not glass on glass. The menu of the editor (``PromptEditorMenu``) is
/// not on this surface either. The menu shows and hides next to the field
/// glass, so the field glass has an id, and the change morphs (D113 answer 2).
///
/// The surface is one accessibility container with ``identifier``, so that a
/// hosted test can read its frame. The chips and the editor stay separate
/// accessibility elements in it.
struct PromptFieldSurface: ViewModifier {
  /// The accessibility identifier of the field surface.
  static let identifier = "prompt-field-surface"

  @Environment(\.editorStyle) private var editorStyle

  func body(content: Content) -> some View {
    content
      .padding(editorStyle.spacing.m)
      .floatingGlass(id: FloatingGlassID.composerField)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier(Self.identifier)
  }
}

/// A menu that the editor of ``PromptInputView`` shows above the field, for
/// example the completion list of ``EditorKitPromptEditor``.
///
/// The editor is in the field glass. So the editor gives the menu with no
/// glass, and the composer puts it on its own glass (D110 (c)).
struct PromptEditorMenu {
  /// The bounds of the editor that gives the menu.
  let anchor: Anchor<CGRect>

  /// The horizontal offset of the caret from the leading edge of the editor,
  /// in points. The menu starts there.
  let caretOffset: CGFloat

  /// The width of the content, in points, so that the layer keeps the menu
  /// inside the field.
  let width: CGFloat

  /// The content of the menu, with no glass.
  let content: AnyView
}

/// The preference that carries the menu of the editor to ``PromptInputView``.
struct PromptEditorMenuKey: PreferenceKey {
  static var defaultValue: PromptEditorMenu? { nil }

  /// Keeps the first menu, so that one editor gives the menu.
  ///
  /// - Parameters:
  ///   - value: The menu so far.
  ///   - nextValue: The menu of the next view.
  static func reduce(value: inout PromptEditorMenu?, nextValue: () -> PromptEditorMenu?) {
    value = value ?? nextValue()
  }
}

/// The layer that shows a ``PromptEditorMenu`` above the field of
/// ``PromptInputView``, on the floating glass of the kit, with the id
/// ``FloatingGlassID/editorMenu`` (`.floatingGlass(id:)`).
///
/// The menu shows and hides next to the field glass in one container, so the
/// change morphs (D113 answer 2). The layer adds no animation, so no morph
/// runs while Reduce Motion is on.
///
/// The layer fills the field. The leading edge of the menu is at the caret of
/// the editor, and the menu stays inside the field: near the trailing edge it
/// moves back so that its trailing edge is the trailing edge of the field. The
/// bottom edge of the menu is the control spacing of EditorKit
/// (`EditorStyle.controlSpacing`) above the top edge of the field. The menu
/// is opaque (``PromptEditorMenuSurface``).
struct PromptEditorMenuLayer: View {
  /// The menu to show.
  let menu: PromptEditorMenu

  /// The leading edge of the menu in the field.
  ///
  /// - Parameters:
  ///   - caret: The caret, from the leading edge of the field, in points.
  ///   - width: The width of the menu, in points.
  ///   - fieldWidth: The width of the field, in points.
  /// - Returns: The caret, or the leading edge that puts the trailing edge of
  ///   the menu at the trailing edge of the field, whichever is less, and no
  ///   less than the leading edge of the field.
  static func leading(caret: CGFloat, width: CGFloat, fieldWidth: CGFloat) -> CGFloat {
    max(0, min(caret, fieldWidth - width))
  }

  var body: some View {
    GeometryReader { proxy in
      menu.content
        .modifier(PromptEditorMenuSurface())
        .padding(
          .leading,
          Self.leading(
            caret: proxy[menu.anchor].minX + menu.caretOffset, width: menu.width,
            fieldWidth: proxy.size.width))
        // The menu and the field are two controls: the control spacing of
        // EditorKit is between them (EditorKit `style.md`, rule 10).
        .editorControlSpacing(.bottom)
        // A frame with no height at the top of the field. The menu is at its
        // bottom, so the menu goes up from the top of the field.
        .frame(width: proxy.size.width, height: 0, alignment: .bottomLeading)
    }
  }
}

/// The surface of a ``PromptEditorMenu``: the theme background in the shape
/// of the floating glass, on the floating glass of the kit with the id
/// ``FloatingGlassID/editorMenu`` (card 01M90K55D5D8H81WG286H8TXF4).
///
/// The surface is opaque. In the glass container of the bottom bar, the
/// glass of each control draws under the content of all controls, so a menu
/// on glass alone showed the state banner and the transcript through its
/// rows (the user: "allowing the status message to bleed through is odd").
/// The menu draws after the banner, so its fill covers the banner, and
/// nothing shows between the menu and the field.
struct PromptEditorMenuSurface: ViewModifier {
  func body(content: Content) -> some View {
    content
      .modifier(PromptEditorMenuFill())
      .floatingGlass(id: FloatingGlassID.editorMenu)
  }
}

/// The opaque fill of a ``PromptEditorMenuSurface``: the theme background
/// in the shape of the floating glass.
struct PromptEditorMenuFill: ViewModifier {
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.themeBackground) private var themeBackground

  /// The colour of the fill in an environment: the theme background.
  ///
  /// - Parameter environment: The environment of the menu.
  /// - Returns: The resolved colour.
  static func color(in environment: EnvironmentValues) -> Color.Resolved {
    environment.themeBackground.resolve(in: environment)
  }

  func body(content: Content) -> some View {
    content
      .background(themeBackground, in: EditorSurface.windowShape(radius: editorStyle.radii.l))
  }
}

#Preview("Composer") {
  @Previewable @State var text = AttributedString()
  @Previewable @State var attachments = PreviewFixtures.attachments
  PromptInputView(text: $text, attachments: $attachments) {}
    .environment(\.sessionModel, .previewSample)
}
