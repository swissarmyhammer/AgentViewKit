import AppKit
@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import Testing

/// Tests that a real key event spells the default CUA chord of its verb
/// through the EditorKit translator.
///
/// The translator spells the chord from `charactersIgnoringModifiers`. An
/// arrow key and End report their function-key characters, so each event
/// spells the `StandardChords` chord of its verb.
@MainActor struct AgentKeymapKeyEventTests {
  /// One key of the test: the characters that AppKit reports for it, its
  /// virtual key code and its modifier flags.
  nonisolated struct Key: Sendable, CustomTestStringConvertible {
    /// The characters of the event.
    let characters: String
    /// The virtual key code on an ANSI keyboard.
    let keyCode: UInt16
    /// The modifier flags of the event: the function-key and the
    /// numeric-pad flags that AppKit adds for the key itself, and the
    /// modifiers that the user holds.
    let flags: NSEvent.ModifierFlags
    /// The verb whose default CUA chord the event spells.
    let verb: AgentCommandVerb

    var testDescription: String { verb.rawValue }
  }

  /// The virtual key code of the Up Arrow key.
  nonisolated static let upArrowKeyCode: UInt16 = 0x7E

  /// The virtual key code of the Down Arrow key.
  nonisolated static let downArrowKeyCode: UInt16 = 0x7D

  /// The virtual key code of the Left Arrow key.
  nonisolated static let leftArrowKeyCode: UInt16 = 0x7B

  /// The virtual key code of the Right Arrow key.
  nonisolated static let rightArrowKeyCode: UInt16 = 0x7C

  /// The virtual key code of the End key.
  nonisolated static let endKeyCode: UInt16 = 0x77

  /// The characters of the Up Arrow key.
  nonisolated static let upArrow = "\u{F700}"

  /// The characters of the Down Arrow key.
  nonisolated static let downArrow = "\u{F701}"

  /// The characters of the Left Arrow key.
  nonisolated static let leftArrow = "\u{F702}"

  /// The characters of the Right Arrow key.
  nonisolated static let rightArrow = "\u{F703}"

  /// The characters of the End key.
  nonisolated static let end = "\u{F72B}"

  /// The flags that AppKit sets on an arrow key event.
  nonisolated static let arrowFlags: NSEvent.ModifierFlags = [.function, .numericPad]

  /// One key event for each kind of key of the agent verbs: the arrows of
  /// the lists, End of Scroll to Bottom, and the Expand All key.
  nonisolated static let keys: [Key] = [
    Key(characters: upArrow, keyCode: upArrowKeyCode, flags: arrowFlags, verb: .jumpToPrevious),
    Key(characters: downArrow, keyCode: downArrowKeyCode, flags: arrowFlags, verb: .jumpToNext),
    Key(characters: end, keyCode: endKeyCode, flags: .function, verb: .scrollToBottom),
    Key(characters: leftArrow, keyCode: leftArrowKeyCode, flags: arrowFlags, verb: .previousRequest),
    Key(characters: rightArrow, keyCode: rightArrowKeyCode, flags: arrowFlags, verb: .nextRequest),
    Key(
      characters: rightArrow, keyCode: rightArrowKeyCode, flags: arrowFlags.union([.option, .shift, .command]),
      verb: .toggleExpandAll),
  ]

  /// Makes a key-down event of `key`.
  ///
  /// - Parameter key: The key.
  /// - Returns: The event.
  static func event(of key: Key) throws -> NSEvent {
    try #require(
      NSEvent.makeKeyEvent(
        characters: key.characters, charactersIgnoringModifiers: key.characters, keyCode: key.keyCode,
        modifiers: key.flags))
  }

  /// A production change that fails this test: a verb takes a chord that no
  /// key event spells, so the key never runs it.
  @Test(arguments: keys)
  func aKeyEventSpellsTheDefaultChordOfItsVerb(key: Key) throws {
    let event = try Self.event(of: key)

    let chord = try #require(KeyChordTranslator.chord(for: event))

    #expect(chord == AgentKeymap.defaultChords[key.verb]?.first)
  }
}
