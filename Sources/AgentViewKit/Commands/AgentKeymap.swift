import EditorCommands

/// The default keys of the agent commands (plan.md §4.1, §11 decision 14).
///
/// | Key | `StandardChords` | Verb |
/// | --- | --- | --- |
/// | Command-Return | `submitNow` | ``AgentCommandVerb/send`` |
/// | Command-Period, Escape | `stop`, `leave` | ``AgentCommandVerb/cancel`` |
/// | Control-Command-C | `copyItemAsText` | ``AgentCommandVerb/copyThread`` |
/// | Control-Shift-Command-C | | ``AgentCommandVerb/copyMessage`` |
/// | Control-Command-Up Arrow | `previousItem` | ``AgentCommandVerb/jumpToPrevious`` |
/// | Control-Command-Down Arrow | `nextItem` | ``AgentCommandVerb/jumpToNext`` |
/// | Control-Command-[ | `previousWaiting` | ``AgentCommandVerb/previousRequest`` |
/// | Control-Command-] | `nextWaiting` | ``AgentCommandVerb/nextRequest`` |
/// | Control-Command-Left Arrow | | ``AgentCommandVerb/goToParent`` |
/// | Control-Command-Right Arrow | | ``AgentCommandVerb/openChild`` |
/// | Control-Option-Command-[ | | ``AgentCommandVerb/previousSibling`` |
/// | Control-Option-Command-] | | ``AgentCommandVerb/nextSibling`` |
/// | Shift-Command-O | | ``AgentCommandVerb/jumpToSession`` |
/// | Option-Command-Right Arrow | | ``AgentCommandVerb/toggleExpandAll`` |
/// | Command-G | | ``AgentCommandVerb/findNextHit`` |
/// | Shift-Command-G | | ``AgentCommandVerb/findPreviousHit`` |
/// | Escape | `leave` | ``AgentCommandVerb/clearSearchHits`` |
///
/// The kit uses the standard Mac keys of Finder, Mail, Notes and Messages
/// (decision of the user, 2026-12-07). A key keeps its text meaning in a text
/// field. While a text input in the scope of a command has the focus, the
/// command is not available, and the key goes on to the text input. The kit
/// command of a key gets the key in a list, a card or an attachment. The keys
/// of the other scopes of the kit are ``open``, ``openWithDownArrow``,
/// ``revealInFinder``, ``save`` and ``close``.
///
/// A verb of ``textInputVerbs`` is not available while a text input in its
/// scope has the focus, so its key goes on to the text input
/// (``TextInputFocus``). A text input outside the scope does not stop it.
///
/// The keys of the shared table of EditorKit, AgentViewKit and KanbanViewKit
/// (D137) are `StandardChords` constants, so this type holds no chord text of
/// its own for them. The keys of the session tree are chords of this type.
/// The keys of the prompts and of the requests are `StandardChords`
/// constants. These keys do not change (decision of the user, 2026-12-07).
/// The shared table names no chord for Copy Message, so
/// ``controlShiftCommandC`` is a chord of this type.
///
/// Command-G and Shift-Command-G are the find keys of the Mac (D137 (a),
/// TestudoApp D207 (f)). The find verbs are not available while a text input
/// has the focus, so there the keys stay the find of the editor (D133).
/// `StandardChords` has no find key but Command-F, so ``findNextHit`` and
/// ``findPreviousHit`` are chords of this type.
///
/// Expand or Collapse All has one key. The verb expands each row, or
/// collapses each row when all rows are expanded, so a second key such as
/// Option-Command-Left Arrow would also expand.
///
/// Escape is the first key of Clear Search Hits and the second key of Stop.
/// A scope binds the first key of each verb before the other keys, so with
/// search hits Escape clears the hits, and with no hits it stops the agent
/// (TestudoApp D207 (f)).
///
/// The definition of each command carries the first key of its verb in
/// `keys[.cua]`, so a menu shows that key. When an ``AgentCommandScope``
/// registers the definitions, `CommandRegistry.register` binds these keys in
/// the CUA layer of the scope. The scope binds each other key of a verb with
/// `bindKey`, with the command id as the source of the binding. Thus Stop
/// shows Command-Period in the menu, and Escape also stops the agent when
/// the thread or the composer has the focus.
///
/// The keys use the EditorKit chord spelling, with the modifier glyphs in the
/// order `⌃⌥⇧⌘`. A key that the focused view uses first, such as Return in
/// the composer, does not get to the scope.
public nonisolated enum AgentKeymap {
  /// The modifier glyph of Command.
  private static let command = "⌘"

  /// The modifier glyphs of Option-Command.
  private static let optionCommand = "⌥⌘"

  /// The modifier glyphs of Control-Command.
  private static let controlCommand = "⌃⌘"

  /// The chord of a named key with modifiers.
  ///
  /// - Parameters:
  ///   - modifiers: The modifier glyphs, in the order `⌃⌥⇧⌘`.
  ///   - key: The named key, such as an arrow key.
  /// - Returns: The chord.
  private static func chord(_ modifiers: String, _ key: KeyChord) -> KeyChord {
    KeyChord(modifiers + key.rawValue)
  }

  /// The Control-Shift-Command-C chord of Copy Message: Copy Thread
  /// (`StandardChords.copyItemAsText`) with Shift. Command-C stays the Copy
  /// of the system Edit menu and of the text views.
  public static let controlShiftCommandC: KeyChord = "⌃⇧⌘C"

  /// The chord of Go to Parent Session: Control-Command-Left Arrow.
  public static let parentSession = chord(controlCommand, .leftArrow)

  /// The chord of Open Child Session: Control-Command-Right Arrow.
  public static let childSession = chord(controlCommand, .rightArrow)

  /// The chord of Previous Sibling Session: Control-Option-Command-[.
  public static let previousSibling: KeyChord = "⌃⌥⌘["

  /// The chord of Next Sibling Session: Control-Option-Command-].
  public static let nextSibling: KeyChord = "⌃⌥⌘]"

  /// The chord of Jump to Session: Shift-Command-O, the Open Quickly key of
  /// Xcode.
  public static let jumpToSession: KeyChord = "⇧⌘O"

  /// The chord of Expand or Collapse All: Option-Command-Right Arrow.
  public static let toggleExpandAll = chord(optionCommand, .rightArrow)

  /// The chord of Open: Command-O.
  public static let open: KeyChord = "⌘O"

  /// The second chord of Open: Command-Down Arrow.
  public static let openWithDownArrow = chord(command, .downArrow)

  /// The chord of Reveal in Finder: Shift-Command-R.
  public static let revealInFinder: KeyChord = "⇧⌘R"

  /// The chord of Save: Shift-Command-S.
  public static let save: KeyChord = "⇧⌘S"

  /// The second chord of Close: Command-W.
  public static let close: KeyChord = "⌘W"

  /// The chord of Find Next Hit: Command-G, the Find Next key of the Mac
  /// (D137 (a)).
  public static let findNextHit: KeyChord = "⌘G"

  /// The chord of Find Previous Hit: Shift-Command-G, the Find Previous key
  /// of the Mac (D137 (a)).
  public static let findPreviousHit: KeyChord = "⇧⌘G"

  /// The default chords of each verb that has keys. The first chord is the
  /// chord that a menu shows.
  public static let defaultChords: [AgentCommandVerb: [KeyChord]] = [
    .send: [StandardChords.submitNow],
    .cancel: [StandardChords.stop, StandardChords.leave],
    .copyThread: [StandardChords.copyItemAsText],
    .copyMessage: [controlShiftCommandC],
    .jumpToPrevious: [StandardChords.previousItem],
    .jumpToNext: [StandardChords.nextItem],
    .previousRequest: [StandardChords.previousWaiting],
    .nextRequest: [StandardChords.nextWaiting],
    .goToParent: [parentSession],
    .openChild: [childSession],
    .previousSibling: [previousSibling],
    .nextSibling: [nextSibling],
    .jumpToSession: [jumpToSession],
    .toggleExpandAll: [toggleExpandAll],
    .findNextHit: [findNextHit],
    .findPreviousHit: [findPreviousHit],
    .clearSearchHits: [StandardChords.leave],
  ]

  /// The verbs whose keys keep their text meaning: a verb of the set is not
  /// available while a text input in its scope has the focus
  /// (``TextInputFocus/availability(in:editingPath:)``).
  static let textInputVerbs: Set<AgentCommandVerb> = [.jumpToSession, .toggleExpandAll]

  /// The default keymap: each chord of ``defaultChords`` bound to the
  /// command id of its verb.
  public static let defaultKeymap: Keymap = {
    var keymap = Keymap()
    for (verb, chord) in sortedChords {
      keymap.bind(chord.asSequence, to: .command(verb.id))
    }
    return keymap
  }()

  /// The entries of ``defaultChords`` in the order that a scope binds them:
  /// the first chord of each verb in the order of the verbs, then
  /// ``secondaryChords``. Thus the bindings have a stable order, and Escape
  /// offers ``AgentCommandVerb/clearSearchHits`` before
  /// ``AgentCommandVerb/cancel``, as in a scope.
  static var sortedChords: [(verb: AgentCommandVerb, chord: KeyChord)] {
    chords { Array($0.prefix(1)) } + secondaryChords
  }

  /// The chords of ``defaultChords`` after the first chord of each verb, in
  /// the order of the verbs. The definition of a command holds only the
  /// first chord, so the scope binds these chords with `bindKey`.
  static var secondaryChords: [(verb: AgentCommandVerb, chord: KeyChord)] {
    chords { Array($0.dropFirst()) }
  }

  /// Binds each chord of ``secondaryChords`` in the CUA layer of `scope`.
  ///
  /// The source of each binding is the command id of its verb. Thus a second
  /// `CommandRegistry.register` of the verb at `scope` removes the binding
  /// first, and a second call of this method does not add it again.
  ///
  /// The call binds no chord of a verb of a group in `groupsOff`, so that
  /// chord resolves to nothing.
  ///
  /// - Parameters:
  ///   - registry: The registry to bind into.
  ///   - scope: The path of the scope.
  ///   - groupsOff: The groups whose verbs get no chord.
  static func bindSecondaryChords(
    into registry: inout CommandRegistry, at scope: FocusPath, groupsOff: Set<AgentCommandGroup> = []
  ) {
    for (verb, chord) in secondaryChords {
      AgentCommandRegistration.bindSecondaryKeys(
        [chord], to: verb.id, group: verb.group, at: scope, into: &registry, groupsOff: groupsOff)
    }
  }

  /// The chords that `select` keeps of each verb, in the order of the verbs.
  ///
  /// - Parameter select: Gives the chords to keep of the chords of a verb.
  /// - Returns: One entry for each kept chord.
  private static func chords(
    _ select: ([KeyChord]) -> [KeyChord]
  ) -> [(verb: AgentCommandVerb, chord: KeyChord)] {
    AgentCommandVerb.allCases.flatMap { verb in
      select(defaultChords[verb] ?? []).map { (verb, $0) }
    }
  }
}
