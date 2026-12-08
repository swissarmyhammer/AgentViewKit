import EditorCommands
import Testing

@testable import AgentViewKit

/// Tests that no two commands in one chain of scopes share a key (decision
/// of the user, 2026-12-07).
///
/// The chains are the thread, each list in the thread (the transcript, the
/// request deck and the session path), a side card in the thread, and an
/// attachment in a message of the transcript or in a side card. Escape is
/// the one shared key: Clear Search Hits and Stop of the thread, and Close of
/// a side card, which is nearer.
///
/// A key of a command binds in one keymap mode. In a mode, a command has its
/// keys of that mode and its CUA keys, because the CUA layer also serves the
/// Vim and the Emacs keymap after their own layers. The test compares the
/// keys of the commands in each mode.
///
/// The `nav.*` commands of the window also use the navigation keys. A verb of
/// a list is nearer to the focus, so it takes the key first, and gives it on
/// to `nav.*` when it is not available. That is the rule of EditorKit, so the
/// chains hold only the commands of the kit.
struct KeyConflictTests {
  /// One key of a command: a chord in a keymap mode.
  nonisolated struct Key: Hashable, Sendable {
    /// The keymap mode of the chord.
    let mode: KeymapMode
    /// The chord.
    let chord: KeyChord
  }

  /// One command of a chain of scopes, and its keys.
  nonisolated struct Owner: Sendable {
    /// The name of the command.
    let name: String
    /// The keys of the command.
    let keys: Set<Key>

    /// The chords of the command in `mode`: its keys of that mode and its
    /// CUA keys.
    ///
    /// - Parameter mode: The keymap mode.
    /// - Returns: The chords.
    func chords(in mode: KeymapMode) -> Set<KeyChord> {
      Set(keys.filter { $0.mode == mode || $0.mode == .cua }.map(\.chord))
    }
  }

  /// One chain of scopes, from the outermost scope.
  nonisolated struct Chain: Sendable, CustomTestStringConvertible {
    /// The name of the chain.
    let name: String
    /// The commands of the scopes of the chain.
    let owners: [Owner]

    var testDescription: String { name }

    /// The chords that two or more commands of the chain share in a keymap
    /// mode.
    var sharedChords: Set<KeyChord> {
      Set(
        AgentKeymap.modes.flatMap { mode in
          let all = owners.flatMap { $0.chords(in: mode) }
          return Dictionary(grouping: all) { $0 }.filter { $0.value.count > 1 }.keys
        })
    }
  }

  /// The commands of the thread verbs whose keys bind at `scope`.
  ///
  /// - Parameter scope: The scope of the thread.
  /// - Returns: One owner for each verb with keys at the scope.
  nonisolated static func verbOwners(at scope: AgentKeyScope) -> [Owner] {
    let bindings = AgentKeymap.bindings.filter { $0.scope == scope }
    return Dictionary(grouping: bindings, by: \.verb).map { verb, bindings in
      Owner(name: verb.rawValue, keys: Set(bindings.map { Key(mode: $0.mode, chord: $0.chord) }))
    }
  }

  /// The owner of a command whose keys are all CUA keys.
  ///
  /// - Parameters:
  ///   - name: The name of the command.
  ///   - chords: The CUA chords of the command.
  /// - Returns: The owner.
  nonisolated static func cuaOwner(_ name: String, _ chords: [KeyChord]) -> Owner {
    Owner(name: name, keys: Set(chords.map { Key(mode: .cua, chord: $0) }))
  }

  /// The commands of a side card.
  nonisolated static let sideCardOwners = SideCardVerb.allCases.map { verb in
    cuaOwner(verb.rawValue, [verb.key].compactMap { $0 } + verb.secondaryKeys)
  }

  /// The commands of an attachment.
  nonisolated static let attachmentOwners = AgentAttachmentVerb.allCases.map { verb in
    cuaOwner(verb.rawValue, [verb.key].compactMap { $0 } + verb.secondaryKeys)
  }

  /// Each chain of scopes of a thread.
  nonisolated static let chains: [Chain] = [
    Chain(name: "thread", owners: verbOwners(at: .thread)),
    Chain(name: "transcript", owners: verbOwners(at: .thread) + verbOwners(at: .transcript)),
    Chain(
      name: "attachment in a message",
      owners: verbOwners(at: .thread) + verbOwners(at: .transcript) + attachmentOwners),
    Chain(name: "request deck", owners: verbOwners(at: .thread) + verbOwners(at: .requestDeck)),
    Chain(name: "session path", owners: verbOwners(at: .thread) + verbOwners(at: .sessionPath)),
    Chain(name: "side card", owners: verbOwners(at: .thread) + sideCardOwners),
    Chain(
      name: "attachment in a side card", owners: verbOwners(at: .thread) + sideCardOwners + attachmentOwners),
  ]

  /// A production change that fails this test: two commands in one chain
  /// of scopes share a key other than Escape in one keymap mode, such as
  /// Previous Request and Go to Parent Session in one scope, or an
  /// attachment verb and a thread verb.
  @Test(arguments: chains)
  func noTwoCommandsOfAChainShareAKeyButEscape(chain: Chain) {
    #expect(chain.sharedChords.isSubset(of: [StandardChords.leave]))
  }

  /// A production change that fails this test: a list scope has no key, so
  /// the chains above test nothing of it.
  @Test(arguments: [AgentKeyScope.transcript, .requestDeck, .sessionPath])
  func eachListScopeHasKeys(scope: AgentKeyScope) {
    #expect(!Self.verbOwners(at: scope).isEmpty)
  }
}
