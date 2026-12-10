import EditorCommands

/// The default keys of the agent commands (plan.md §4.1, §11 decision 14).
///
/// | Key: CUA, Vim, Emacs | `StandardChords` | Scope | Verb |
/// | --- | --- | --- | --- |
/// | Command-Period, Escape | `stop`, `leave` | thread | ``AgentCommandVerb/cancel`` |
/// | Escape | `leave` | thread | ``AgentCommandVerb/clearSearchHits`` |
/// | Shift-Command-O | | thread | ``AgentCommandVerb/jumpToSession`` |
/// | Command-G | | thread | ``AgentCommandVerb/findNextHit`` |
/// | Shift-Command-G | | thread | ``AgentCommandVerb/findPreviousHit`` |
/// | Option-Shift-Command-Right Arrow | `expandAll` | thread | ``AgentCommandVerb/toggleExpandAll`` |
/// | Option-Up Arrow, {, Meta-{ | `previousGroupKeys` | transcript | ``AgentCommandVerb/jumpToPrevious`` |
/// | Option-Down Arrow, }, Meta-} | `nextGroupKeys` | transcript | ``AgentCommandVerb/jumpToNext`` |
/// | Left Arrow, h, Control-B | `backKeys` | request deck | ``AgentCommandVerb/previousRequest`` |
/// | Right Arrow, l, Control-F | `forwardKeys` | request deck | ``AgentCommandVerb/nextRequest`` |
///
/// The kit uses the standard Mac keys of Finder, Mail, Notes and Messages
/// (decision of the user, 2026-12-07). A key keeps its text meaning in a text
/// field. The kit command of a key gets the key in a list, a card or an
/// attachment. The keys of the other scopes of the kit are ``open``,
/// `StandardChords.open`, ``revealInFinder``, ``save`` and ``close``.
///
/// A navigation key moves the focus in the list that has the focus. It is the
/// key of the keymap in use: the arrows in CUA, the letters in Vim and the
/// motion keys in Emacs. Each navigation key comes from the role tables of
/// `StandardChords`, and the kit has no navigation chord of its own
/// (decision of the user, 2026-12-08). In the transcript, a vertical list,
/// the Up and Down Arrows and Home and End are always the previous and the
/// next item and the first and the last item (`nav.up`, `nav.down`,
/// `nav.firstSibling`, `nav.lastSibling` of EditorKit). A prompt is a group
/// of the transcript, so Previous and Next Prompt are the keys of the role
/// previous and next group (`previousGroupKeys`, `nextGroupKeys`). Scroll to
/// Top and Scroll to Bottom have no key, so Home and End stay the first and
/// the last item, and Command-Up Arrow stays Enclosing. Scroll to Top has its
/// menu item and its palette row; Scroll to Bottom has its pill too. The
/// request deck is a horizontal list, so Previous and Next
/// Request are `backKeys` and `forwardKeys`. The crumb bar of the session
/// path is a horizontal list too: the Left and Right Arrows are the
/// previous and the next crumb (`nav.left`, `nav.right` of EditorKit), and
/// the kit binds no key there. Go to Parent Session, Open Child Session and
/// Previous and Next Sibling Session have no key: they change the shown
/// session, not the focused crumb, so a key there would act on the wrong
/// session. They keep their menu items and their palette rows. The keys
/// bind at the scope of the list (``AgentKeyScope``): the transcript or the
/// request deck, so no chain of scopes binds one key to two verbs. No navigation key
/// binds at the thread scope, so the composer keeps its arrows. While a text
/// view has the focus, the key router of EditorKit gives each navigation key
/// to the text view first: an arrow or an Emacs key moves the caret, and a
/// Vim letter types. The `nav.*` commands of the window use the same keys. A
/// verb nearer to the focus takes the key first. When the verb is not
/// available, for example Previous Prompt at the first prompt, the key goes
/// on to `nav.*`. Previous and Next Prompt start at the focused row. They
/// scroll the transcript to the prompt and move the focus to the prompt row,
/// as `nav.previousGroup` and `nav.nextGroup` move the focus into the group
/// (``PromptJump``). With no focused row, they start at the first row in view,
/// and the focus stays.
///
/// Command-Down Arrow and Command-Up Arrow are `StandardChords.open` and
/// `StandardChords.enclosing`: drill wins, panes otherwise (decision of the
/// user, 2026-12-08). EditorKit binds both at `nav.drillIn` and
/// `nav.drillOut` of the window, so each list of the kit gets them. The
/// attachment chips and ``AgentRowList`` bind `StandardChords.open` to their
/// Open, as Finder does.
///
/// The copy verbs have no key. Edit > Copy (Command-C) runs the standard
/// role `std.copy` at the focus, and the role copies the focused item (HIG
/// The menu bar: Copy "Duplicates the selected data"; card ^twkd2yt):
/// Copy Message at a message or at an item in a message, Copy Tool Call at a
/// tool call, Copy Request at a request card, Copy Session Title at a crumb
/// of the session path, and the Copy of an attachment at a file chip or an
/// image (``AgentAttachmentVerb/copyAttachment``). Each scope of
/// ``copyRoleVerbs`` binds the role to its copy verbs (``AgentCopyRole``).
/// Where no item can copy, Edit > Copy copies the whole thread: Copy Thread
/// stays a command of its own, in the Session menu. A text view takes Copy
/// itself, so Command-C still copies the selected text. A binding of
/// Command-C would go to the key router before the text view, so the kit
/// binds no Command-C.
///
/// Expand All has one key, the Expand All key of Notes. The verb expands
/// each row, or collapses each row when all rows are expanded, and its title
/// tells which: Expand All or Collapse All. Thus the Collapse All key
/// (`StandardChords.collapseAll`) does not run it: that key would expand
/// while one row is collapsed. Option-Command-Right Arrow stays the key of
/// EditorKit that expands one section.
///
/// The key of a verb of ``textInputVerbs`` keeps its text meaning: while an
/// editable text view has the focus, the key router of EditorKit gives the
/// key to the text view first (`CommandDefinition.keysYieldToTextInput`).
/// The verb stays available, so a menu click or the palette runs it also
/// while the composer has the focus.
///
/// Command-G and Shift-Command-G are the find keys of the Mac (D137 (a),
/// TestudoApp D207 (f)). The find verbs are not available while a text input
/// has the focus, so there the keys stay the find of the editor (D133).
/// `StandardChords` has no find key but Command-F, so ``findNextHit`` and
/// ``findPreviousHit`` are chords of this type.
///
/// Escape is the first key of Clear Search Hits and the second key of Stop.
/// A scope binds the first key of each verb before the other keys, so with
/// search hits Escape clears the hits, and with no hits it stops the agent
/// (TestudoApp D207 (f)).
///
/// The definition of each command at the thread scope carries the first CUA
/// key of its verb, so a menu shows that key (``definitionKey(of:)``). When
/// an ``AgentCommandScope`` registers the definitions,
/// `CommandRegistry.register` binds these keys at the thread scope. The scope
/// binds each other key (``secondaryBindings``) with `bindKey`, with the
/// command id as the source of the binding, at the thread scope or at the
/// scope of the list of the verb. A menu reads the key of a row from the
/// walk of the key at the focus, so it shows Option-Up Arrow for Previous Prompt
/// while the transcript has the focus.
///
/// The keys of the composer are not in this table: Return, Command-Return,
/// Command-Period and Escape bind at the scope of the composer
/// (``ComposerCommandRegistration``). Return is Send Message, the default
/// action of the composer, and Command-Return is Send Now. Escape in the
/// composer runs Leave Composer, which moves the focus out of the editor and
/// keeps the draft, so Escape is Stop only outside a text input (D137).
///
/// The keys use the EditorKit chord spelling, with the modifier glyphs in the
/// order `⌃⌥⇧⌘`. A key that the focused view uses first does not get to the
/// scope.
public nonisolated enum AgentKeymap {
  /// The keymap modes of EditorKit, in the order that a scope binds them.
  static let modes: [KeymapMode] = [.cua, .vim, .emacs]

  /// The key table of a Mac key: the chord in the CUA layer, which also
  /// serves the Vim and the Emacs keymap after their own layers.
  ///
  /// - Parameter chord: The chord.
  /// - Returns: The table.
  private static func mac(_ chord: KeyChord) -> [KeymapMode: KeyChord] {
    [.cua: chord]
  }

  /// The chord of Jump to Session: Shift-Command-O, the Open Quickly key of
  /// Xcode.
  public static let jumpToSession: KeyChord = "⇧⌘O"

  /// The chord of Open: Command-O.
  public static let open: KeyChord = "⌘O"

  /// The chord of Reveal in Finder: Shift-Command-R.
  public static let revealInFinder: KeyChord = "⇧⌘R"

  /// The chord of Save: Shift-Command-S.
  public static let save: KeyChord = "⇧⌘S"

  /// The second chord of Close: Command-W.
  public static let close: KeyChord = "⌘W"

  /// The chord of Find Next: Command-G, the Find Next key of the Mac
  /// (D137 (a)).
  public static let findNextHit: KeyChord = "⌘G"

  /// The chord of Find Previous: Shift-Command-G, the Find Previous key
  /// of the Mac (D137 (a)).
  public static let findPreviousHit: KeyChord = "⇧⌘G"

  /// The default keys of each verb that has keys: the scope where they bind,
  /// and one key table for each key. This is the one place of the choice of
  /// the keys.
  public static let defaultKeys: [AgentCommandVerb: AgentVerbKeys] = [
    .cancel: AgentVerbKeys(scope: .thread, tables: [mac(StandardChords.stop), mac(StandardChords.leave)]),
    .jumpToPrevious: AgentVerbKeys(scope: .transcript, tables: [StandardChords.previousGroupKeys]),
    .jumpToNext: AgentVerbKeys(scope: .transcript, tables: [StandardChords.nextGroupKeys]),
    .previousRequest: AgentVerbKeys(scope: .requestDeck, tables: [StandardChords.backKeys]),
    .nextRequest: AgentVerbKeys(scope: .requestDeck, tables: [StandardChords.forwardKeys]),
    .jumpToSession: AgentVerbKeys(scope: .thread, tables: [mac(jumpToSession)]),
    .toggleExpandAll: AgentVerbKeys(scope: .thread, tables: [mac(StandardChords.expandAll)]),
    .findNextHit: AgentVerbKeys(scope: .thread, tables: [mac(findNextHit)]),
    .findPreviousHit: AgentVerbKeys(scope: .thread, tables: [mac(findPreviousHit)]),
    .clearSearchHits: AgentVerbKeys(scope: .thread, tables: [mac(StandardChords.leave)]),
  ]

  /// The CUA chords of each verb that has keys, in the order of its key
  /// tables. For a verb at the thread scope, the first chord is the chord
  /// that its definition carries (``definitionKey(of:)``). A verb at a list
  /// scope has no key in its definition: a menu shows its key from the walk
  /// of the key at the focus, while the list has the focus.
  public static var defaultChords: [AgentCommandVerb: [KeyChord]] {
    defaultKeys.mapValues { $0.tables.compactMap { $0[.cua] } }
  }

  /// The copy verbs that each scope binds to the standard role `std.copy`,
  /// in the order of their choice (``AgentCopyRole``).
  ///
  /// The transcript binds Copy Message and Copy Tool Call: the role copies
  /// the focused message, or the message of a focused item in it, or the
  /// focused tool call. The request deck binds Copy Request, for a
  /// permission card and an elicitation card. The thread scope binds Copy
  /// Session Title, for a crumb of the session path, and Copy Thread. Each
  /// binding offers the role (`ClaimPolicy.offers`): where the verb of a
  /// scope is not available, such as at a row that copies nothing, Edit >
  /// Copy goes on to the scope around it, and at last to Copy Thread.
  static let copyRoleVerbs: [AgentKeyScope: [AgentCommandVerb]] = [
    .thread: [.copySessionTitle, .copyThread],
    .transcript: [.copyMessage, .copyToolCall],
    .requestDeck: [.copyRequest],
  ]

  /// The verbs whose keys keep their text meaning: the definition of a verb
  /// of the set yields its keys to an editable text view that has the focus
  /// (`CommandDefinition.keysYieldToTextInput`). The verb stays available, so
  /// a menu click and the palette run it.
  static let textInputVerbs: Set<AgentCommandVerb> = [.jumpToSession, .toggleExpandAll]

  /// The key that the definition of `verb` carries, so that a menu shows it:
  /// the CUA chord of the first key table of a verb at the thread scope.
  ///
  /// - Parameter verb: The verb.
  /// - Returns: The chord, or `nil` for a verb with no key at the thread
  ///   scope.
  static func definitionKey(of verb: AgentCommandVerb) -> KeyChord? {
    guard let keys = defaultKeys[verb], keys.scope == .thread else { return nil }
    return keys.tables.first?[.cua]
  }

  /// Each default binding, in the order of the verbs, of the key tables of a
  /// verb, and of the ``modes``.
  static var bindings: [AgentKeyBinding] {
    AgentCommandVerb.allCases.flatMap { verb -> [AgentKeyBinding] in
      guard let keys = defaultKeys[verb] else { return [] }
      return keys.tables.flatMap { table in
        modes.compactMap { mode in
          table[mode].map { AgentKeyBinding(verb: verb, scope: keys.scope, mode: mode, chord: $0) }
        }
      }
    }
  }

  /// The bindings that a scope binds with `bindKey`: each binding but the
  /// ``definitionKey(of:)`` of its verb, in the order of ``bindings``.
  static var secondaryBindings: [AgentKeyBinding] {
    bindings.filter { !$0.isDefinitionKey }
  }

  /// Binds each binding of ``secondaryBindings`` of a verb that `isBound`
  /// accepts, at the thread scope or at the list scope of the verb.
  ///
  /// The source of each binding is the command id of its verb. Thus a second
  /// `CommandRegistry.register` of the verb at the thread scope removes the
  /// binding there first.
  ///
  /// At a list scope, the call also registers the definition of the verb,
  /// with no keys of its own. Thus a key at the list scope resolves to the
  /// verb only while the verb is available, as at the thread scope: when it
  /// is not available, the key goes on to `nav.*`, and the menu hint of
  /// `nav.*` stays. The call removes the definitions and the keys at the
  /// list scopes before it registers them, so a second call does not add
  /// them again, and a verb that `isBound` no longer accepts loses them.
  ///
  /// - Parameters:
  ///   - registry: The registry to bind into.
  ///   - thread: The path of the thread scope.
  ///   - isBound: Tells if a verb gets its keys: the scope registers the verb
  ///     and its group is on.
  ///   - definition: Makes the definition of a verb for its list scope.
  static func bindSecondaryKeys(
    into registry: inout CommandRegistry, at thread: FocusPath, isBound: (AgentCommandVerb) -> Bool,
    definition: (AgentCommandVerb) -> CommandDefinition
  ) {
    removeListBindings(from: &registry, at: thread)
    for (verb, keys) in defaultKeys where keys.scope != .thread && isBound(verb) {
      registry.register(definition(verb), at: keys.scope.path(inThreadAt: thread), bindKeys: false)
    }
    for binding in secondaryBindings where isBound(binding.verb) {
      AgentCommandRegistration.bindSecondaryKeys(
        [binding.chord], to: binding.verb.id, group: nil, at: binding.scope.path(inThreadAt: thread),
        into: &registry, mode: binding.mode)
    }
  }

  /// Removes the definition and the keys of each verb at the list scopes of
  /// the thread scope at `thread`. The keys at the thread scope go with the
  /// definitions there.
  ///
  /// - Parameters:
  ///   - registry: The registry to remove the definitions and the keys from.
  ///   - thread: The path of the thread scope.
  static func removeListBindings(from registry: inout CommandRegistry, at thread: FocusPath) {
    for (verb, keys) in defaultKeys where keys.scope != .thread {
      registry.unregister(verb.id, at: keys.scope.path(inThreadAt: thread))
    }
  }
}

/// The default keys of one verb: the scope where they bind, and one key
/// table for each key of the verb.
public nonisolated struct AgentVerbKeys: Equatable, Sendable {
  /// The scope where the keys bind.
  public let scope: AgentKeyScope

  /// One table for each key of the verb, with the chord of the key in each
  /// keymap mode that binds it. The CUA chord of the first table of a verb at
  /// the thread scope is the chord that a menu shows.
  public let tables: [[KeymapMode: KeyChord]]
}

/// One default binding of a verb: a chord in one keymap mode, at a scope of
/// the thread.
nonisolated struct AgentKeyBinding: Equatable, Sendable {
  /// The verb.
  let verb: AgentCommandVerb

  /// The scope where the chord binds.
  let scope: AgentKeyScope

  /// The keymap mode of the chord.
  let mode: KeymapMode

  /// The chord.
  let chord: KeyChord

  /// Tells if the definition of the verb carries the chord, so
  /// `CommandRegistry.register` binds it and the scope does not.
  var isDefinitionKey: Bool {
    mode == .cua && chord == AgentKeymap.definitionKey(of: verb)
  }
}
