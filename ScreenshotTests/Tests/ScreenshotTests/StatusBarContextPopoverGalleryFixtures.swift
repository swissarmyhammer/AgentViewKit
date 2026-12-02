@testable import AgentViewKit
import EditorStyle
import FoundationModelsACP
import SwiftUI

/// The fixtures of the "Status Bar – Context Popover" image: the content of
/// the popover of the context gauge for a use of 45% of the window, with a
/// breakdown of its parts (Testudo D228).
///
/// A popover is its own window, so the image shows the content view
/// (``ContextUsagePopover``) on the background of the screen, with the
/// margin that the popover gives it, and not a live popover.
enum StatusBarContextPopoverGalleryFixtures {
  /// The size of the image.
  static let size = CGSize(width: 360, height: 420)

  /// The size of the context window, in tokens.
  static let windowSize = 200_000

  /// The parts of the breakdown, in wire order. They add up to 90,000
  /// tokens, 45% of the window. The `other` part is less than zero, so its
  /// legend row has no chip.
  static let parts: [(String, Int)] = [
    ("systemPrompt", 12_000), ("toolDefinitions", 18_000), ("agentInstructions", 6_000),
    ("messages", 30_000), ("toolCalls", 4_000), ("toolOutput", 16_000), ("attachments", 4_500),
    ("other", -500),
  ]

  /// The `usage` update of the image, with the breakdown of ``parts`` in
  /// `_meta.sah.contextBreakdown`.
  static var usage: UsageUpdate {
    let entries = parts.map { JSONValue.object(["part": .string($0.0), "tokens": .number(Double($0.1))]) }
    return UsageUpdate(
      size: windowSize, used: parts.map(\.1).reduce(0, +),
      meta: .object(["sah": .object(["contextBreakdown": .array(entries)])]))
  }

  /// The image.
  static var gallery: some View {
    StatusBarContextPopoverGallery()
  }
}

/// The content of the popover, with the margin of the popover.
private struct StatusBarContextPopoverGallery: View {
  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    ContextUsagePopover(usage: StatusBarContextPopoverGalleryFixtures.usage)
      .padding(editorStyle.spacing.l)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}
