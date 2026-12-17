import AppKit
import SwiftUI

/// The moving highlight of a ``ShimmerView``: the label in the highlight
/// color, shown through a gradient mask that a repeating Core Animation
/// animation moves.
///
/// The animation lives in the render server, so the main thread does no work
/// for a frame: SwiftUI evaluates nothing, and no display link runs. A
/// `TimelineView(.animation)` instead evaluates its content for each frame of
/// the display, as long as the view shows.
///
/// The mask is transparent where the label shows its base color, and opaque
/// at the center of the highlight. The center moves from one half width
/// before the label to one half width after it, one time in each
/// ``ShimmerView/period``, as a keyframe animation of the gradient
/// locations, so each frame equals the clamped gradient of the label.
struct ShimmerHighlight: NSViewRepresentable {
  /// The key of the animation on the mask layer.
  static let animationKey = "shimmer-sweep"

  /// The key path of the animation: the stops of the mask gradient.
  static let animationKeyPath = "locations"

  /// The count of keyframes of one pass. The highlight is linear between two
  /// keyframes; the clamp at the ends of the label bends the path, and
  /// this many keyframes keep the error below one pixel on a wide label.
  static let keyframeCount = 64

  /// The text of the label.
  let text: String

  /// The font of the label, or `nil` for the default font.
  let font: Font?

  /// The color of the label at the center of the highlight.
  let color: Color

  @Environment(\.layoutDirection) private var layoutDirection

  /// The stops of the mask gradient for a center of the highlight.
  ///
  /// - Parameter center: The center, as a fraction of the label width.
  /// - Returns: Five locations: the start, the start of the rise, the center,
  ///   the end of the fall, and the end.
  static func locations(center: Double) -> [NSNumber] {
    [
      ShimmerView.gradientStart,
      ShimmerView.clamped(center - ShimmerView.highlightHalfWidth),
      ShimmerView.clamped(center),
      ShimmerView.clamped(center + ShimmerView.highlightHalfWidth),
      ShimmerView.gradientEnd,
    ].map { NSNumber(value: $0) }
  }

  /// The repeating animation that moves the highlight across the label.
  static func sweepAnimation() -> CAKeyframeAnimation {
    let first = ShimmerView.gradientStart - ShimmerView.highlightHalfWidth
    let last = ShimmerView.gradientEnd + ShimmerView.highlightHalfWidth
    let animation = CAKeyframeAnimation(keyPath: animationKeyPath)
    animation.values = (0...keyframeCount).map { step in
      locations(center: first + Double(step) / Double(keyframeCount) * (last - first))
    }
    animation.calculationMode = .linear
    animation.duration = ShimmerView.period
    animation.repeatCount = .infinity
    animation.isRemovedOnCompletion = false
    return animation
  }

  /// The mask layer, with its animation.
  ///
  /// - Parameter layoutDirection: The direction in which the highlight moves.
  static func makeMaskLayer(layoutDirection: LayoutDirection) -> CAGradientLayer {
    let layer = CAGradientLayer()
    let clear = CGColor(gray: 0, alpha: 0)
    let opaque = CGColor(gray: 0, alpha: 1)
    layer.colors = [clear, clear, opaque, clear, clear]
    layer.locations = locations(center: ShimmerView.gradientStart - ShimmerView.highlightHalfWidth)
    layer.startPoint = CGPoint(x: layoutDirection == .rightToLeft ? 1 : 0, y: 0.5)
    layer.endPoint = CGPoint(x: layoutDirection == .rightToLeft ? 0 : 1, y: 0.5)
    layer.add(sweepAnimation(), forKey: animationKey)
    return layer
  }

  func makeNSView(context: Context) -> HighlightView {
    let view = HighlightView(rootView: label)
    view.layer?.mask = Self.makeMaskLayer(layoutDirection: layoutDirection)
    return view
  }

  func updateNSView(_ view: HighlightView, context: Context) {
    #if DEBUG
      BodyEvaluationCounter.note(ShimmerView.evaluationKey)
    #endif
    view.hosting.rootView = label
  }

  /// The label in the highlight color, at the top leading edge of its place.
  private var label: AnyView {
    AnyView(
      Text(text)
        .font(font)
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, layoutDirection))
  }

  /// The view that holds the label, and masks it.
  final class HighlightView: NSView {
    /// The hosting view of the label.
    let hosting: NSHostingView<AnyView>

    init(rootView: AnyView) {
      hosting = NSHostingView(rootView: rootView)
      hosting.sizingOptions = []
      super.init(frame: .zero)
      wantsLayer = true
      addSubview(hosting)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    override func layout() {
      super.layout()
      hosting.frame = bounds
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      layer?.mask?.frame = bounds
      CATransaction.commit()
    }

    /// The window of a view can change; the animation of the mask stays on the
    /// layer, and this puts it back when a layer lost it.
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if let mask = layer?.mask, mask.animation(forKey: ShimmerHighlight.animationKey) == nil {
        mask.add(ShimmerHighlight.sweepAnimation(), forKey: ShimmerHighlight.animationKey)
      }
    }
  }
}
