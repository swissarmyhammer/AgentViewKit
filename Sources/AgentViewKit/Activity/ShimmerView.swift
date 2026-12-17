import EditorStyle
import SwiftUI

/// A label with a highlight that moves across it (plan.md §5, §9 B).
///
/// Streaming text and reasoning use this view to show that the agent works.
/// When Reduce Motion is on, the view shows a static label (plan.md §6).
///
/// VoiceOver reads the text as the label. In a `DEBUG` build, the
/// accessibility value is ``animatingValue`` or ``staticValue``, so that a
/// test can see the motion state.
public struct ShimmerView: View {
  /// The accessibility identifier of the view.
  public static let identifier = "shimmer"

  /// The accessibility value, in a `DEBUG` build, while the highlight moves.
  public static let animatingValue = "animating"

  /// The accessibility value, in a `DEBUG` build, while the label is static.
  public static let staticValue = "static"

  #if DEBUG
    /// The key under which a debug build counts each evaluation of the view
    /// (``BodyEvaluationCounter``): the body, and each update of the moving
    /// highlight. A highlight that the render server moves adds none after
    /// the first layout.
    public static let evaluationKey = "shimmer"
  #endif

  /// The time for one pass of the highlight, in seconds.
  static let period: TimeInterval = 1.6

  /// The half width of the highlight, as a fraction of the label width.
  static let highlightHalfWidth = 0.2

  /// The start of the gradient, as a fraction of the label width.
  static let gradientStart = 0.0

  /// The end of the gradient, as a fraction of the label width.
  static let gradientEnd = 1.0

  /// The text of the label.
  let text: String

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.font) private var font
  @Environment(\.themeForeground) private var themeForeground
  @Environment(\.themeSecondary) private var themeSecondary

  /// Makes a shimmering label.
  ///
  /// - Parameter text: The text of the label.
  public init(text: String) {
    self.text = text
  }

  /// Limits a location to the gradient.
  ///
  /// The Swift 6.4 standard library has no public `Comparable.clamped(to:)`
  /// for a value. SwiftUI has one, but its access level is `package`. Thus
  /// this function uses `min` and `max`. Use the standard function when a
  /// supported Swift version makes it public.
  ///
  /// - Parameter location: A location, as a fraction of the label width.
  /// - Returns: The location, from ``gradientStart`` to ``gradientEnd``.
  static func clamped(_ location: Double) -> Double {
    min(max(location, gradientStart), gradientEnd)
  }

  public var body: some View {
    #if DEBUG
      let _ = BodyEvaluationCounter.note(Self.evaluationKey)
    #endif
    return label
      .accessibilityElement(children: .combine)
      #if DEBUG
        .accessibilityValue(Text(reduceMotion ? Self.staticValue : Self.animatingValue))
      #endif
      .accessibilityIdentifier(Self.identifier)
  }

  /// The static label, or the label with the moving highlight.
  ///
  /// The base label is a SwiftUI text, which gives the size, the baseline and
  /// the accessibility label. The highlight is the same text in the
  /// foreground color over it, which ``ShimmerHighlight`` shows through a
  /// mask that Core Animation moves: the render server animates the mask, so
  /// the main thread does nothing for each frame.
  @ViewBuilder private var label: some View {
    if reduceMotion {
      Text(text)
        .foregroundStyle(themeSecondary)
    } else {
      Text(text)
        .foregroundStyle(themeSecondary)
        .overlay {
          ShimmerHighlight(text: text, font: font, color: themeForeground)
            .accessibilityHidden(true)
        }
    }
  }
}

#Preview("Shimmer") {
  ShimmerView(text: "Thinking")
}
