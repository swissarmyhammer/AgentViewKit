import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsTestSupport
import EditorTestSupport
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for the navigation keys of the thread verbs, each at the scope of
/// the list that has the focus (decision of the user, 2026-12-07).
///
/// A navigation key is the EditorKit key of the keymap in use: an arrow in
/// CUA, a letter in Vim, an Emacs motion key in Emacs. Each comes from a
/// role table of `StandardChords` (decision of the user, 2026-12-08). The
/// transcript is a vertical list: its item keys stay the item moves of
/// EditorKit, and Previous and Next Prompt are the group keys. The
/// transcript and the request deck are scopes in the thread scope, so no
/// scope chain binds one key to two verbs. The crumb bar of the session path
/// has no list scope and no kit key. The tests register the thread scope in a registry whose tree has
/// the scopes of the lists, as the views give them. No test shows a window.
@MainActor struct ScopedNavigationKeysTests {
  /// One navigation verb of a list: the EditorKit key table that it uses,
  /// and the scope of the list where its keys bind.
  nonisolated struct NavigationKey: Sendable, CustomTestStringConvertible {
    /// The verb.
    let verb: AgentCommandVerb
    /// The EditorKit key table of the verb.
    let keys: [KeymapMode: KeyChord]
    /// The scope where the keys bind.
    let scope: AgentKeyScope

    var testDescription: String { verb.rawValue }
  }

  /// The navigation keys that the user decided, by scope.
  nonisolated static let navigationKeys: [NavigationKey] = [
    NavigationKey(verb: .jumpToPrevious, keys: StandardChords.previousGroupKeys, scope: .transcript),
    NavigationKey(verb: .jumpToNext, keys: StandardChords.nextGroupKeys, scope: .transcript),
    NavigationKey(verb: .previousRequest, keys: StandardChords.backKeys, scope: .requestDeck),
    NavigationKey(verb: .nextRequest, keys: StandardChords.forwardKeys, scope: .requestDeck),
  ]

  /// The id of the command that stands for `nav.previousGroup` of the
  /// window in the fall-through test.
  static let navPreviousGroupID: CommandID = "nav.previousGroup"

  /// The registry and the paths of one test.
  struct Fixture {
    /// The registry with the thread scope registered.
    var registry: CommandRegistry
    /// The target of the thread scope.
    let target: AgentCommandTarget
    /// The path of the thread scope.
    let thread: FocusPath
    /// The path of the scope of the agent message of the transcript.
    let message: FocusPath
    /// The path of the scope of the tool call of the transcript.
    let toolCall: FocusPath

    /// The path of `scope` in the thread of the fixture.
    ///
    /// - Parameter scope: The scope.
    /// - Returns: The path.
    func path(of scope: AgentKeyScope) -> FocusPath {
      scope.path(inThreadAt: thread)
    }

    /// The actions that `chord` binds in `mode` at exactly `path`.
    ///
    /// - Parameters:
    ///   - chord: The chord.
    ///   - mode: The keymap mode.
    ///   - path: The path of the scope.
    /// - Returns: The actions, in binding order.
    func actions(of chord: KeyChord, mode: KeymapMode = .cua, at path: FocusPath) -> [KeymapAction] {
      registry.keymapStack(for: mode, at: path).bindings(for: KeySequence(canonical: chord.rawValue))
        .map(\.action)
    }

    /// Registers the thread scope again, as the mount does after an update.
    ///
    /// - Parameter groupsOff: The groups that the host turns off.
    mutating func register(groupsOff: Set<AgentCommandGroup>) {
      AgentCommandRegistration.register(target, at: thread, into: &registry, groupsOff: groupsOff)
    }
  }

  /// Makes a fixture of a session with a user message, a tool call and an
  /// agent message, and registers the thread scope.
  ///
  /// - Parameters:
  ///   - pasteboard: The pasteboard of the copy verbs.
  ///   - groupsOff: The groups that the host turns off.
  /// - Returns: The fixture.
  static func makeFixture(
    pasteboard: any AgentViewKit.Pasteboard = NSPasteboard.general,
    groupsOff: Set<AgentCommandGroup> = []
  ) -> Fixture {
    let session = SessionModel.preview(transcript: [
      .user("Why?"), .toolCall(title: "Read", kind: .read, status: .completed), .agent("Because."),
    ])
    let target = AgentCommandTarget()
    target.session = session
    target.pasteboard = pasteboard
    let thread = FocusPath.root(AgentCommandTarget.segment(for: session))
    let transcript = AgentKeyScope.transcript.path(inThreadAt: thread)
    let agentEntry = session.transcript[2]
    let messageSegment = AgentScopeKind.message(rowKey: agentEntry.rowKey)
    let message = transcript.appending(messageSegment)
    let toolCall = transcript.appending(session.transcript[1].itemScopeSegment)
    var registry = CommandRegistry()
    for scope in AgentKeyScope.allCases {
      // Each list scope is a children-only scope, as `agentKeyScope(_:)`
      // makes it in the views.
      registry.tree = registry.tree.merging(
        nil, by: .scope, at: scope.path(inThreadAt: thread), targeting: scope.segment == nil ? nil : .childrenOnly)
    }
    registry.tree = registry.tree.merging(
      { $0.contributeSubject(messageSegment, agentEntry) }, by: .scope, at: message)
    registry.tree = registry.tree.merging(nil, by: .scope, at: toolCall)
    var fixture = Fixture(registry: registry, target: target, thread: thread, message: message, toolCall: toolCall)
    fixture.register(groupsOff: groupsOff)
    return fixture
  }

  // MARK: - Navigation keys

  /// A production change that fails this test: a navigation verb does not
  /// bind the key of each keymap mode at the scope of its list, such as the
  /// Down Arrow of Next Prompt in the transcript.
  @Test(arguments: navigationKeys)
  func eachKeyOfTheVerbBindsAtTheScopeOfItsList(key: NavigationKey) throws {
    let fixture = Self.makeFixture()
    let path = fixture.path(of: key.scope)

    let actions = try AgentKeymap.modes.map { mode in
      fixture.actions(of: try #require(key.keys[mode]), mode: mode, at: path)
    }

    #expect(actions == AgentKeymap.modes.map { _ in [.command(key.verb.id)] })
  }

  /// A production change that fails this test: a navigation key binds at
  /// the thread scope, so it runs in each list of the thread, and the
  /// composer, the deck and the crumbs share one key.
  @Test(arguments: navigationKeys)
  func theThreadScopeBindsNoNavigationKey(key: NavigationKey) throws {
    let fixture = Self.makeFixture()

    let chord = try #require(key.keys[.cua])

    #expect(fixture.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.thread) == .unbound)
  }

  /// The key tables of the item moves of a vertical list: the previous and
  /// the next item, and the first and the last item (`nav.up`, `nav.down`,
  /// `nav.firstSibling` and `nav.lastSibling` of EditorKit).
  nonisolated static let itemKeys: [[KeymapMode: KeyChord]] = [
    StandardChords.previousKeys, StandardChords.nextKeys, StandardChords.firstKeys, StandardChords.lastKeys,
  ]

  /// A production change that fails this test: a verb of the transcript
  /// takes an item key, such as the Up Arrow for Previous Prompt or End for
  /// Scroll to Bottom. In a vertical list, the Up and Down Arrows and Home
  /// and End always move to the previous, the next, the first and the last
  /// item (decision of the user, 2026-12-08).
  @Test func noVerbTakesAnItemKeyInTheTranscript() throws {
    let fixture = Self.makeFixture()

    for table in Self.itemKeys {
      for mode in AgentKeymap.modes {
        let chord = try #require(table[mode])
        #expect(
          fixture.registry.resolveKey(chord.asSequence, mode: mode, at: fixture.message) == .unbound,
          "\(chord.rawValue) in \(mode)")
      }
    }
  }

  /// A production change that fails this test: a kit verb takes
  /// Command-Down Arrow or Command-Up Arrow in the transcript. These keys are
  /// Open and Enclosing of `nav.drillIn` and `nav.drillOut` of EditorKit:
  /// drill wins, panes otherwise (decision of the user, 2026-12-08).
  @Test func theDrillKeysGoOnToNavInTheTranscript() {
    let fixture = Self.makeFixture()

    for chord in [StandardChords.open, StandardChords.enclosing] {
      #expect(
        fixture.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.message) == .unbound,
        "\(chord.rawValue)")
    }
  }

  /// A production change that fails this test: a verb of the session tree
  /// gets a key. Go to Parent, Open Child and the siblings change the shown
  /// session and not the focused crumb, so the arrows of the crumb bar stay
  /// the `nav.left` and `nav.right` moves between the crumbs.
  @Test func noVerbOfTheSessionTreeHasAKey() {
    for verb in [AgentCommandVerb.goToParent, .openChild, .previousSibling, .nextSibling] {
      #expect(AgentKeymap.defaultKeys[verb] == nil, "\(verb.rawValue)")
    }
  }

  /// A production change that fails this test: Scroll to Bottom gets a key.
  /// EditorKit has no role for the last group of a list, and End is the last
  /// item, so the verb has its pill and its menu item and no key.
  @Test func scrollToBottomHasNoKey() {
    #expect(AgentKeymap.defaultKeys[.scrollToBottom] == nil)
  }

  /// A production change that fails this test: Scroll to Top gets a key.
  /// Home is the first item, and Command-Up Arrow is Enclosing (decision of
  /// the user, 2026-12-08), so the verb has its menu item and its palette
  /// row and no key.
  @Test func scrollToTopHasNoKey() {
    #expect(AgentKeymap.defaultKeys[.scrollToTop] == nil)
  }

  /// The id of the command that stands for `nav.firstSibling` of the window
  /// in the first item test.
  static let navFirstSiblingID: CommandID = "nav.firstSibling"

  /// A production change that fails this test: the first item key of a
  /// keymap mode, Home in CUA, `g g` in Vim and Meta-< in Emacs, runs Scroll
  /// to Top in the transcript and not `nav.firstSibling` of the window. The
  /// test makes Scroll to Top available, so a binding of the key to the
  /// verb takes the key.
  @Test(arguments: AgentKeymap.modes)
  func theFirstItemKeyGoesOnToNavInTheTranscript(mode: KeymapMode) throws {
    var fixture = Self.makeFixture()
    let anchors = ScrollAnchorManager()
    anchors.noteVisible(ids: [try #require(fixture.target.session?.transcript.last?.rowKey)])
    fixture.target.anchors = anchors
    try #require(fixture.target.availability(of: .scrollToTop, payload: nil).isAvailable)
    let log = CommandRunLog()
    let first = try #require(StandardChords.firstKeys[mode])
    fixture.registry.register(
      .makeRecording(id: Self.navFirstSiblingID, keys: [mode: first], log: log), at: fixture.thread)

    try #require(fixture.registry.performKey(KeySequence(canonical: first.rawValue), mode: mode, at: fixture.message))

    #expect(log.runs.map(\.id) == [Self.navFirstSiblingID])
  }

  /// A production change that fails this test: a key of a list verb that is
  /// not available stops at the list, so `nav.*` of the window does not get
  /// it. With no scroll anchors, Previous Prompt is not available, and the
  /// previous group key of each keymap mode goes on to the command of
  /// `nav.previousGroup` at the thread: Option-Up Arrow in CUA, { in Vim and
  /// Meta-{ in Emacs. The transcript scope is a children-only scope, as in
  /// the views, and the key goes through it.
  @Test(arguments: AgentKeymap.modes)
  func theKeyOfAVerbThatIsNotAvailableGoesOnToNav(mode: KeymapMode) throws {
    var fixture = Self.makeFixture()
    let log = CommandRunLog()
    let previousGroup = try #require(StandardChords.previousGroupKeys[mode])
    fixture.registry.register(
      .makeRecording(id: Self.navPreviousGroupID, keys: [mode: previousGroup], log: log), at: fixture.thread)
    let transcript = fixture.registry.tree.nodes.first { $0.path == fixture.path(of: .transcript) }
    try #require(transcript?.targeting == .childrenOnly)

    try #require(fixture.registry.performKey(previousGroup.asSequence, mode: mode, at: fixture.message))

    #expect(log.runs.map(\.id) == [Self.navPreviousGroupID])
  }

  /// A production change that fails this test: a group that the host turns
  /// off at a later registration keeps the keys of its verbs at the scope of
  /// a list.
  @Test func aGroupThatGoesOffLosesItsKeysAtTheScopeOfAList() throws {
    var fixture = Self.makeFixture()
    let previousGroup = try #require(StandardChords.previousGroupKeys[.cua])

    fixture.register(groupsOff: [.navigate])

    #expect(fixture.actions(of: previousGroup, at: fixture.path(of: .transcript)).isEmpty)
  }

  /// A production change that fails this test: the deregistration of the
  /// thread scope keeps a key at the scope of a list, so a key runs a verb
  /// of a thread that is gone.
  @Test func theDeregistrationRemovesTheKeysAtTheScopeOfAList() throws {
    var fixture = Self.makeFixture()
    let left = try #require(StandardChords.backKeys[.cua])

    AgentCommandRegistration.deregister(at: fixture.thread, from: &fixture.registry)

    #expect(fixture.actions(of: left, at: fixture.path(of: .requestDeck)).isEmpty)
  }

  // MARK: - Copy

  /// A production change that fails this test: Edit > Copy at a message
  /// does not copy the message, as Copy in Mail copies the selected message.
  @Test func theCopyRoleAtAMessageCopiesTheMessage() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let fixture = Self.makeFixture(pasteboard: pasteboard)

      _ = fixture.registry.resolveRole(.copy, from: fixture.message)

      #expect(pasteboard.string(forType: .string) == "Because.")
    }
  }

  /// A production change that fails this test: Edit > Copy at a tool call
  /// copies the whole thread, and not the focused tool call (HIG The menu
  /// bar: Copy "Duplicates the selected data"; card ^twkd2yt).
  @Test func theCopyRoleAtAToolCallCopiesTheToolCall() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let fixture = Self.makeFixture(pasteboard: pasteboard)

      _ = fixture.registry.resolveRole(.copy, from: fixture.toolCall)

      #expect(pasteboard.string(forType: .string) == "**Read**: completed (read)")
    }
  }

  /// A production change that fails this test: Edit > Copy at the thread
  /// scope, with no item focused, no longer copies the thread.
  @Test func theCopyRoleWithNoItemCopiesTheThread() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let fixture = Self.makeFixture(pasteboard: pasteboard)

      _ = fixture.registry.resolveRole(.copy, from: fixture.thread)

      #expect(pasteboard.string(forType: .string) == "User:\nWhy?\n\nAssistant:\nBecause.")
    }
  }

  /// A production change that fails this test: the copy verbs take a key of
  /// their own, which a key router gives to the registry before a text view,
  /// so Command-C no longer copies the text of a text view.
  @Test func noCopyVerbHasAKey() {
    for verb in AgentKeymap.copyRoleVerbs.values.joined() {
      #expect(AgentKeymap.defaultKeys[verb] == nil, "\(verb)")
    }
  }

  /// A production change that fails this test: the clipboard group goes off
  /// at a later registration, and Edit > Copy still copies.
  @Test func aClipboardGroupThatGoesOffLosesTheCopyRoles() {
    var fixture = Self.makeFixture()

    fixture.register(groupsOff: [.clipboard])

    #expect(fixture.registry.resolveRole(.copy, from: fixture.message) == .unhandled)
  }

  /// A production change that fails this test: the deregistration keeps a
  /// copy role, so Edit > Copy runs a verb of a thread that is gone.
  @Test func theDeregistrationRemovesTheCopyRoles() {
    var fixture = Self.makeFixture()

    AgentCommandRegistration.deregister(at: fixture.thread, from: &fixture.registry)

    #expect(fixture.registry.resolveRole(.copy, from: fixture.message) == .unhandled)
  }
}
