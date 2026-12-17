import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The live cue of a status symbol: the symbol, at the same place, with a
/// repeating Core Animation fade.
///
/// Each SwiftUI symbol effect (`.variableColor`, `.pulse`, `.breathe`) and
/// each repeating SwiftUI animation keeps the main thread busy for as long as
/// it runs: in a measure of an idle window, each used a full core of the
/// main thread. The fade of a layer runs in the render server and costs the
/// main thread nothing.
///
/// The fade shows the symbol in a hosting view that holds the environment of
/// the symbol: the style, the theme, the secondary color, the chrome place, the font
/// and the layout direction.
struct LiveGlyphPulse: NSViewRepresentable {
  /// The key of the animation on the layer.
  static let animationKey = "live-glyph-pulse"

  /// The lowest opacity of the fade.
  static let lowestOpacity: Float = 0.3

  /// The time of one fade out and in, in seconds.
  static let period: TimeInterval = 1.8

  /// The name of the SF Symbol.
  let systemImage: String

  /// The tone of the symbol.
  let tone: EditorSymbol.Tone

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary
  @Environment(\.isOnChrome) private var isOnChrome
  @Environment(\.font) private var font
  @Environment(\.imageScale) private var imageScale
  @Environment(\.layoutDirection) private var layoutDirection

  /// The repeating fade.
  static func fadeAnimation() -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 1.0
    animation.toValue = lowestOpacity
    animation.duration = period / 2
    animation.autoreverses = true
    animation.repeatCount = .infinity
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.isRemovedOnCompletion = false
    return animation
  }

  func makeNSView(context: Context) -> PulseView {
    PulseView(rootView: symbol)
  }

  func updateNSView(_ view: PulseView, context: Context) {
    view.hosting.rootView = symbol
  }

  /// The symbol with the environment of the place.
  private var symbol: AnyView {
    AnyView(
      EditorSymbolImage(systemName: systemImage, tone: tone)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .font(font)
        .imageScale(imageScale)
        .environment(\.editorStyle, editorStyle)
        .environment(\.editorTheme, editorTheme)
        .environment(\.themeSecondary, themeSecondary)
        .environment(\.isOnChrome, isOnChrome)
        .environment(\.layoutDirection, layoutDirection))
  }

  /// The view that holds the symbol and fades.
  final class PulseView: NSView {
    /// The hosting view of the symbol.
    let hosting: NSHostingView<AnyView>

    init(rootView: AnyView) {
      hosting = NSHostingView(rootView: rootView)
      hosting.sizingOptions = []
      super.init(frame: .zero)
      wantsLayer = true
      addSubview(hosting)
      layer?.add(LiveGlyphPulse.fadeAnimation(), forKey: LiveGlyphPulse.animationKey)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    override func layout() {
      super.layout()
      hosting.frame = bounds
    }

    /// Puts the fade back when the layer lost it.
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if layer?.animation(forKey: LiveGlyphPulse.animationKey) == nil {
        layer?.add(LiveGlyphPulse.fadeAnimation(), forKey: LiveGlyphPulse.animationKey)
      }
    }
  }
}
