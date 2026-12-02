import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

/// The parts of the context window of a session, from the
/// `_meta.sah.contextBreakdown` key of its last `usage` update (Testudo
/// D228).
///
/// The key holds `[{"part": String, "tokens": Int}]`. The tokens of all
/// parts add up to the `used` tokens of the update, and the `other` part
/// can be less than zero. Each `usage` update replaces
/// `SessionModel.usage`, so a breakdown never keeps the parts of an older
/// update.
public struct ContextBreakdown: Hashable, Sendable {
  /// One part of the context window.
  public struct Part: Hashable, Sendable {
    /// The raw name of the part, such as `systemPrompt`.
    public let name: String
    /// The tokens of the part. The `other` part can be less than zero.
    public let tokens: Int

    /// The localized label of the part, or the raw name of a part that is
    /// not known (``ContextBreakdown/label(forPart:)``).
    public var label: String { ContextBreakdown.label(forPart: name) }
  }

  /// The names of the known parts, in the display order.
  public static let knownPartNames = [
    "systemPrompt", "toolDefinitions", "agentInstructions", "messages", "toolCalls", "toolOutput",
    "attachments", otherPartName,
  ]

  /// The name of the part of the tokens that no other part holds.
  static let otherPartName = "other"

  /// The parts: the known parts in the order of ``knownPartNames``, with the
  /// unknown parts, in wire order, before the `other` part.
  public let parts: [Part]

  /// The parts with a name that is not known, in wire order.
  public var unknownParts: [Part] {
    parts.filter { !Self.knownPartNames.contains($0.name) }
  }

  /// Reads the breakdown of a `usage` update.
  ///
  /// - Parameter usage: The update.
  /// - Returns: The breakdown, or `nil` when the metadata of the update has
  ///   no `sah.contextBreakdown` list with one or more parts. An entry that
  ///   has no text `part` or no whole number `tokens` is no part.
  public init?(usage: UsageUpdate) {
    guard case .object(let meta)? = usage.meta, case .object(let sah)? = meta["sah"],
      case .array(let entries)? = sah["contextBreakdown"]
    else { return nil }
    let wireParts = entries.compactMap(Self.part(of:))
    guard !wireParts.isEmpty else { return nil }
    parts = Self.ordered(wireParts)
  }

  /// The tokens of a part.
  ///
  /// - Parameter name: The raw name of the part.
  /// - Returns: The tokens of the first part with the name, or `nil` when
  ///   the breakdown has no such part.
  public func tokens(ofPart name: String) -> Int? {
    parts.first { $0.name == name }?.tokens
  }

  /// The localized label of a part.
  ///
  /// - Parameter name: The raw name of the part.
  /// - Returns: The label of a known part, such as "System Prompt", or the
  ///   raw name of a part that is not known.
  public static func label(forPart name: String) -> String {
    switch name {
    case "systemPrompt": String(localized: "System Prompt", bundle: .module)
    case "toolDefinitions": String(localized: "Tool Definitions", bundle: .module)
    case "agentInstructions": String(localized: "Agent and Skill Instructions", bundle: .module)
    case "messages": String(localized: "Messages", bundle: .module)
    case "toolCalls": String(localized: "Tool Calls", bundle: .module)
    case "toolOutput": String(localized: "Tool Output", bundle: .module)
    case "attachments": String(localized: "Files and Attachments", bundle: .module)
    case otherPartName: String(localized: "Other", bundle: .module)
    default: name
    }
  }

  /// The part of one entry of the list.
  ///
  /// - Parameter entry: The entry.
  /// - Returns: The part, or `nil` when the entry has no text `part` or no
  ///   whole number `tokens`.
  private static func part(of entry: JSONValue) -> Part? {
    guard case .object(let members) = entry, case .string(let name)? = members["part"],
      case .number(let value)? = members["tokens"], let tokens = Int(exactly: value)
    else { return nil }
    return Part(name: name, tokens: tokens)
  }

  /// The parts in the display order.
  ///
  /// - Parameter wireParts: The parts in wire order.
  /// - Returns: The known parts other than `other` in the order of
  ///   ``knownPartNames``, then the unknown parts in wire order, then the
  ///   `other` part.
  private static func ordered(_ wireParts: [Part]) -> [Part] {
    let rank = { (part: Part) -> Int in
      if part.name == otherPartName { return knownPartNames.count }
      return knownPartNames.firstIndex(of: part.name) ?? (knownPartNames.count - 1)
    }
    return wireParts.enumerated()
      .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
      .map(\.element)
  }
}
