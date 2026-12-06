import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The chrome of a block that shows terminal output: ``TerminalView`` and
/// ``CommandOutputView``.
///
/// The block is a section of the row card around it, or a row card of its
/// own when it is in no card (``RowCardSection``), with the colors of the
/// terminal palette of the EditorKit theme (`Theme.terminalPalette`): the
/// terminal background of a theme that sets one fills the block, and the
/// terminal foreground is the foreground style of the block. The color runs
/// of the output use the same palette, so the text and the fill agree.
///
/// D113 removes the fills of content cards, but the terminal background of a
/// theme stays (the answer to AVK-8aa). The terminal background is terminal
/// data, the same as the editor background of a theme. It is not a custom
/// fill. The palette sets the ANSI colors 0 to 15 for this background, so the
/// output has good contrast only on it. Do not remove this fill.
///
/// A theme that sets no terminal background, such as the default
/// `SystemTheme`, gives a block with no fill: kit views are clear by default
/// (^4rck1pf). The content behind the block shows through it, and
/// ``ANSIText`` remaps the ANSI grays so that they contrast with it
/// (`TerminalPalette+Contrast.swift`). `TerminalContrastHostedTests` holds
/// the contrast.
struct TerminalBlockFrame: ViewModifier {
  @Environment(\.editorTheme) private var editorTheme

  func body(content: Content) -> some View {
    let palette = editorTheme.terminalPalette
    content
      .foregroundStyle(palette[.foreground])
      .rowCardSection(fill: palette.hasBackground ? palette[.background] : nil)
  }
}

extension View {
  /// Gives this block the chrome of a block that shows terminal output: a
  /// section of the row card around it, or a row card of its own, with the
  /// colors of the terminal palette (``TerminalBlockFrame``).
  ///
  /// - Returns: The block in its chrome.
  func terminalBlock() -> some View {
    modifier(TerminalBlockFrame())
  }
}
