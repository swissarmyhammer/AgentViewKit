import SwiftUI
import Testing

@testable import AgentViewKit

/// The context gauge is a horseshoe: the arc of each state, its round end
/// cap and its line. The tests read the structure of the shapes and the
/// numbers of the geometry; no test draws or reads a pixel.
@MainActor @Suite struct ContextGaugeTests {
  /// A use and the state that the gauge shows for it: the fraction of the
  /// run, the percentage, the trim of the arc and the over state.
  struct Case: Sendable, CustomTestStringConvertible {
    let name: String
    let fraction: Double
    let percentage: Int?
    let trim: Double
    let isOver: Bool
    var testDescription: String { name }
  }

  /// The states of the gauge: no use known, 0%, 45%, 85%, 100%, over the
  /// limit.
  nonisolated static let cases = [
    Case(name: "unknown", fraction: 0, percentage: nil, trim: 0, isOver: false),
    Case(name: "0%", fraction: 0, percentage: 0, trim: 0, isOver: false),
    Case(name: "45%", fraction: 0.45, percentage: 45, trim: 0.45, isOver: false),
    Case(name: "85%", fraction: 0.85, percentage: 85, trim: 0.85, isOver: false),
    Case(name: "100%", fraction: 1, percentage: 100, trim: 1, isOver: false),
    Case(name: "over", fraction: 1, percentage: 120, trim: 1, isOver: true),
    Case(name: "no number", fraction: .nan, percentage: nil, trim: 0, isOver: false),
  ]

  /// A production change that fails this test: the length of the arc is not
  /// the amount of the use, or the over state is missed.
  @Test(arguments: cases) func theStateOfAUseHasItsTrimAndOverFlag(_ test: Case) {
    let state = ContextGaugeState(fraction: test.fraction, percentage: test.percentage)

    #expect(state == ContextGaugeState(trim: test.trim, isOver: test.isOver))
  }

  /// A production change that fails this test: an arc of no use leaves a
  /// path, so its round cap draws a dot at 0%.
  @Test func anArcOfNothingHasNoPath() {
    #expect(ContextGaugeArc(fraction: 0).path(in: CGRect(x: 0, y: 0, width: 18, height: 18)).isEmpty)
  }

  /// A production change that fails this test: the horseshoe does not span
  /// the frame, or its gap is not at the bottom, so the full arc reaches the
  /// lowest point of the circle.
  @Test func theFullArcSpansTheFrameAndLeavesTheBottomOpen() {
    let frame = CGRect(x: 0, y: 0, width: 20, height: 20)

    let box = ContextGaugeArc(fraction: 1).path(in: frame).boundingRect

    #expect(abs(box.width - frame.width) < 0.01)
    #expect(abs(box.minY) < 0.01)
    // The arc ends at 45 degrees below the east: short of the bottom.
    #expect(box.maxY < frame.maxY - 1)
  }

  /// A production change that fails this test: the arc of a part of the
  /// sweep ends at another angle, so the length is not the amount.
  @Test(arguments: [0.25, 0.5, 0.75]) func theEndOfAnArcIsAtItsFractionOfTheSweep(_ fraction: Double) throws {
    let frame = CGRect(x: 0, y: 0, width: 20, height: 20)
    let end = try #require(ContextGaugeArc(fraction: fraction).path(in: frame).currentPoint)

    let degrees = ContextGaugeGeometry.startDegrees + ContextGaugeGeometry.sweepDegrees * fraction
    let radius = frame.width / 2
    #expect(abs(end.x - (radius + radius * cos(degrees * .pi / 180))) < 0.01)
    #expect(abs(end.y - (radius + radius * sin(degrees * .pi / 180))) < 0.01)
  }

  /// A production change that fails this test: the animated value of the
  /// shape is not the fraction, so the arc cannot ease.
  @Test func theArcAnimatesItsFraction() {
    var arc = ContextGaugeArc(fraction: 0.2)
    arc.animatableData = 0.6

    #expect(arc.fraction == 0.6)
  }

  /// A production change that fails this test: the end of the arc is flat,
  /// so the gauge has no rounded end cap in the light and the dark scheme.
  @Test func theStrokeHasARoundCap() {
    let style = ContextGaugeGeometry.strokeStyle(width: 3)

    #expect(style.lineCap == .round)
    #expect(style.lineWidth == 3)
  }

  /// A production change that fails this test: the line does not scale to
  /// the side, or it grows with an increased contrast no more.
  @Test(arguments: [(14.0, 2.24), (18.0, 2.88), (58.0, 9.28), (4.0, 1.5)])
  func theLineWidthScalesToTheSide(side: Double, width: Double) {
    #expect(abs(ContextGaugeGeometry.lineWidth(side: side, increasedContrast: false) - width) < 0.001)
    let stronger = ContextGaugeGeometry.lineWidth(side: side, increasedContrast: true)
    #expect(abs(stronger - width * ContextGaugeGeometry.increasedContrastLineScale) < 0.001)
  }

  /// A production change that fails this test: the increased contrast
  /// makes the track weaker.
  @Test func anIncreasedContrastStrengthensTheTrack() {
    #expect(ContextGaugeGeometry.increasedContrastTrackOpacity > ContextGaugeGeometry.trackOpacity)
  }

  /// The use, the style of the text and of the gauge, and the value that
  /// VoiceOver reads, at each state (the colors are the three bands of
  /// the thresholds of the `context` module: green below 50, yellow below 80,
  /// red from 80, with the edges of the bands).
  nonisolated static let levels: [(used: Int, style: StatusLineStyle, value: String)] = [
    (0, "green", "0% of context used"), (45, "green", "45% of context used"),
    (49, "green", "49% of context used"), (50, "yellow", "50% of context used"),
    (65, "yellow", "65% of context used"), (79, "yellow", "79% of context used"),
    (80, "red", "80% of context used"), (85, "red", "85% of context used"), (100, "red", "100% of context used"),
    (120, "red", "120% of context used"),
  ]

  /// A production change that fails this test: the color of the gauge is not
  /// the color of the text at a level, or the accessibility value is not the
  /// real percentage, over the limit too.
  @Test(arguments: levels) func theGaugeAgreesWithTheTextAtEachLevel(
    used: Int, style: StatusLineStyle, value: String
  ) throws {
    var definition = StatusLines.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$gauge$percentage")
    let input = StatusLineInput(contextUsed: used, contextSize: 100)

    let spans = try #require(StatusLineRenderer.moduleSpans(.context, definition: definition, input: input))

    #expect(spans.map(\.style) == [style, style])
    #expect(spans.first?.accessibilityValue == value)
    #expect(spans.last?.plainText == "\(used)")
  }
}
