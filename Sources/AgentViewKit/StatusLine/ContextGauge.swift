import SwiftUI

/// The numbers of the context gauge: the horseshoe, its stroke and its
/// states. Each number has a name here, and the tests read the same names.
nonisolated enum ContextGaugeGeometry {
  /// The sweep of the horseshoe, in degrees: three quarters of a circle.
  static let sweepDegrees = 270.0

  /// The angle where the horseshoe starts, in degrees from the east, going
  /// clockwise on the screen: the lower left. The 90 degrees of the gap are
  /// then centered at the bottom (the south is at 90 degrees).
  static let startDegrees = 135.0

  /// The line width of the horseshoe, as a part of the side of the gauge. At
  /// the 18 points of the status bar the line is about 3 points, and at the
  /// 14 points of an icon of a line it is about 2.2 points.
  static let lineWidthRatio = 0.16

  /// The smallest line width, in points, so a very small gauge keeps a line
  /// that is clear at one pixel of a standard display.
  static let minimumLineWidth: CGFloat = 1.5

  /// The line width with an increased contrast, as a multiple of the normal
  /// line width.
  static let increasedContrastLineScale: CGFloat = 1.25

  /// The width of the ring edge of the track with an increased contrast, in
  /// points.
  static let ringEdgeWidth: CGFloat = 0.75

  /// The opacity of the track of the gray of the text.
  static let trackOpacity = 0.28

  /// The opacity of the track with an increased contrast.
  static let increasedContrastTrackOpacity = 0.4

  /// The opacity of the ring edge with an increased contrast.
  static let ringEdgeOpacity = 0.7

  /// The percentage over which the context is over its limit.
  static let limitPercentage = 100

  /// The size of the mark of an over state, as a part of the side of the
  /// gauge.
  static let overMarkRatio = 0.5

  /// The duration of the ease of the arc when the use changes, in seconds.
  static let easeDuration = 0.25

  /// The stroke of the track and of the fill: a round cap at each end, so
  /// the end of the arc is a half circle in the light and the dark scheme.
  ///
  /// - Parameter width: The line width.
  /// - Returns: The stroke style.
  static func strokeStyle(width: CGFloat) -> StrokeStyle {
    StrokeStyle(lineWidth: width, lineCap: .round)
  }

  /// The line width of a gauge.
  ///
  /// - Parameters:
  ///   - side: The side of the gauge, in points.
  ///   - increasedContrast: `true` for an increased contrast of the system.
  /// - Returns: The width of the stroke of the track and of the fill.
  static func lineWidth(side: CGFloat, increasedContrast: Bool) -> CGFloat {
    let width = max(minimumLineWidth, side * lineWidthRatio)
    return increasedContrast ? width * increasedContrastLineScale : width
  }
}

/// What a context gauge shows for a use of the context window: how much of
/// the horseshoe is filled, and whether the use is over the limit.
nonisolated struct ContextGaugeState: Equatable, Sendable {
  /// The part of the horseshoe that is filled, from 0 to 1. The length of
  /// the arc is the amount of the use.
  let trim: Double

  /// `true` when the use is more than the context window: the arc is full,
  /// and the gauge adds the mark of the over state.
  let isOver: Bool

  /// A state with its parts given.
  ///
  /// - Parameters:
  ///   - trim: The filled part of the horseshoe, from 0 to 1.
  ///   - isOver: `true` for a use over the limit.
  init(trim: Double, isOver: Bool) {
    self.trim = trim
    self.isOver = isOver
  }

  /// The state of a use.
  ///
  /// - Parameters:
  ///   - fraction: The used part, from 0 to 1.
  ///   - percentage: The real used percentage, or `nil` before the first
  ///     `usage` update.
  init(fraction: Double, percentage: Int?) {
    isOver = (percentage ?? 0) > ContextGaugeGeometry.limitPercentage
    trim = isOver ? 1 : min(max(fraction.isNaN ? 0 : fraction, 0), 1)
  }
}

/// The horseshoe of the context gauge: an arc of 270 degrees with the gap at
/// the bottom, filled from its start by a part of its sweep.
///
/// The shape draws the center line of the arc. Stroke it with a round cap;
/// ``strokeBorder(_:style:)`` keeps the whole stroke inside the frame. A
/// fraction of 0 draws no path, so a round cap leaves no dot.
nonisolated struct ContextGaugeArc: InsettableShape {
  /// The part of the sweep that the path covers, from 0 to 1.
  var fraction: Double

  /// The inset of the frame, in points.
  var insetAmount: CGFloat = 0

  var animatableData: Double {
    get { fraction }
    set { fraction = newValue }
  }

  func inset(by amount: CGFloat) -> ContextGaugeArc {
    var arc = self
    arc.insetAmount += amount
    return arc
  }

  func path(in rect: CGRect) -> Path {
    guard fraction > 0 else { return Path() }
    let frame = rect.insetBy(dx: insetAmount, dy: insetAmount)
    let start = Angle.degrees(ContextGaugeGeometry.startDegrees)
    let end = Angle.degrees(ContextGaugeGeometry.startDegrees + ContextGaugeGeometry.sweepDegrees * fraction)
    var path = Path()
    // In the flipped coordinates of SwiftUI, `clockwise: false` is the
    // direction that grows the angle: clockwise on the screen.
    path.addArc(
      center: CGPoint(x: frame.midX, y: frame.midY), radius: min(frame.width, frame.height) / 2,
      startAngle: start, endAngle: end, clockwise: false)
    return path
  }
}

/// The context gauge of the status line and of the status bar: a horseshoe
/// with a gray track and a filled arc in the color of the percentage text
/// (the user, 2026-12-17: "filled arc, text's colour").
///
/// The length of the arc is the amount of the use, and its color is the
/// level, the same color as the text beside it (the color of the threshold
/// of the `context` module). The ends of the arc are round. At 0% the track
/// is empty, with no fill and no dot. Over the limit the arc is full, in the
/// color of the text, with a mark in the center; the text keeps the real
/// percentage. With motion allowed the arc eases when the use changes; with
/// reduced motion it jumps. With an increased contrast the line is wider, the
/// track is stronger and has a ring edge.
///
/// In the status bar (``SwiftUI/EnvironmentValues/statusLineGaugeSide``) the
/// gauge has the side ``barSide``; in the status line it has the side of an
/// icon of the line (``StatusLineIcons/side(forPointSize:)``). The gauge
/// draws no text: a percentage beside it is a text run of the format, such
/// as `$percentage`.
struct ContextGaugeView: View {
  /// The used part of the context window, from 0 to 1.
  let fraction: Double

  /// The used percentage of the context window, or `nil` before the first
  /// `usage` update.
  let percentage: Int?

  /// The accessibility value, such as "42% of context used".
  let accessibilityValue: String

  /// The color of the gauge run: the color of the style of the percentage
  /// text, with the dimmed opacity for a dimmed style.
  let color: Color

  /// The side of the gauge in the status bar, in points. It is larger than
  /// an icon of the line, so that the horseshoe is clear in the round item
  /// of the `minimal` bar, where the gauge is the whole content. It leaves 2
  /// points above and below in the row (``DefaultPromptAccessory/rowItemHeight``),
  /// so it does not touch the edge of its glass. The two bar presets have the
  /// same side, so the text does not change the size of the gauge.
  static let barSide: CGFloat = 18

  @Environment(\.statusLineGaugeSide) private var givenSide
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let side = givenSide ?? StatusLineIcons.side(forPointSize: StatusLineText.pointSize)
    ContextGaugeFigure(
      state: ContextGaugeState(fraction: fraction, percentage: percentage), color: color, side: side,
      animates: !reduceMotion, increasedContrast: contrast == .increased
    )
    // The center of the gauge is at the center of the capital letters of
    // the line, at each side of the gauge.
    .alignmentGuide(.firstTextBaseline) { ($0.height + StatusLineText.capHeight) / 2 }
    // The gauge gives its use as text, and not its raw fraction.
    .accessibilityElement(children: .ignore)
    .accessibilityValue(Text(verbatim: accessibilityValue))
  }
}

/// The picture of a context gauge, with its motion and its contrast given
/// by value. ``ContextGaugeView`` gives the values of the environment; the
/// pictures of the review gallery and the tests give them to draw a state
/// that the system setting would give.
struct ContextGaugeFigure: View {
  /// The state to draw.
  let state: ContextGaugeState

  /// The color of the filled arc.
  let color: Color

  /// The side of the figure, in points.
  let side: CGFloat

  /// `true` to ease the arc when the state changes.
  let animates: Bool

  /// `true` to draw the line wider, the track stronger and the ring edge.
  let increasedContrast: Bool

  var body: some View {
    let width = ContextGaugeGeometry.lineWidth(side: side, increasedContrast: increasedContrast)
    let edge = increasedContrast ? ContextGaugeGeometry.ringEdgeWidth : 0
    ZStack {
      if increasedContrast {
        ContextGaugeArc(fraction: 1)
          .strokeBorder(
            Color.primary.opacity(ContextGaugeGeometry.ringEdgeOpacity),
            style: ContextGaugeGeometry.strokeStyle(width: width + 2 * edge))
      }
      ContextGaugeArc(fraction: 1)
        .strokeBorder(track, style: ContextGaugeGeometry.strokeStyle(width: width))
      ContextGaugeArc(fraction: state.trim)
        .strokeBorder(color, style: ContextGaugeGeometry.strokeStyle(width: width))
        .animation(animates ? .easeOut(duration: ContextGaugeGeometry.easeDuration) : nil, value: state.trim)
      if state.isOver {
        Text(verbatim: "!")
          .font(.system(size: side * ContextGaugeGeometry.overMarkRatio, weight: .heavy, design: .rounded))
          .foregroundStyle(color)
      }
    }
    .frame(width: side, height: side)
  }

  /// The gray of the track.
  private var track: Color {
    Color.primary.opacity(
      increasedContrast ? ContextGaugeGeometry.increasedContrastTrackOpacity : ContextGaugeGeometry.trackOpacity)
  }
}
