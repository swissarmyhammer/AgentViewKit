import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The status line draws the `$gauge` reference of the `context` module as
/// a SwiftUI `Gauge` with an accessibility value (^weywm7x).
///
/// Each test reads the accessibility tree of a line in a window that is
/// never ordered in (``ControlProbe``), so no test shows a window or takes
/// the focus.
@MainActor @Suite struct StatusLineGaugeViewTests {
  /// The tokens in the context window of the line.
  static let used = 42

  /// The size of the context window of the line.
  static let size = 100

  /// The accessibility identifier of the `context` module.
  static let contextIdentifier = StatusLineView.identifier(for: .context)

  /// A line that shows only the `context` module, with the format
  /// `$gauge`.
  ///
  /// - Parameters:
  ///   - used: The tokens in the context window, or `nil` for no `usage`
  ///     update.
  ///   - size: The size of the context window, or `nil`.
  /// - Returns: The line.
  static func gaugeLine(used: Int?, size: Int?) throws -> some View {
    var definition = StatusLines.defaultDefinition
    definition.format = try StatusLineFormat(parsing: "$context")
    definition.context.format = try StatusLineFormat(parsing: "$gauge")
    return StatusLineContent(
      input: StatusLineInput(contextUsed: used, contextSize: size), definition: definition, path: [],
      rootTitle: nil, select: { _ in })
  }

  /// A production change that fails this test: the line draws the gauge
  /// with no accessibility value, so VoiceOver reads no use.
  @Test func theGaugeGivesTheUseAsTheValueOfTheModule() async throws {
    let line = try Self.gaugeLine(used: Self.used, size: Self.size)

    let value = await ControlProbe.read(Self.contextIdentifier, in: line, accessibilityValue(of:))

    #expect(value == "42% of context used")
  }

  /// A production change that fails this test: the line draws nothing for
  /// a session with no `usage` update, and not an empty gauge, or the
  /// empty gauge gives a use of 0%.
  @Test func theEmptyGaugeGivesNoUseYetAsTheValueOfTheModule() async throws {
    let line = try Self.gaugeLine(used: nil, size: nil)

    let value = await ControlProbe.read(Self.contextIdentifier, in: line, accessibilityValue(of:))

    #expect(value == "No context use yet")
  }

  /// A production change that fails this test: the size of the circular
  /// style of macOS changes, so the gauge does not scale to its side.
  @Test func theCircularStyleHasTheSideThatTheGaugeScales() {
    let gauge = Gauge(value: StatusLineSpan.fullGauge) { EmptyView() }.gaugeStyle(.accessoryCircular)

    let size = NSHostingView(rootView: gauge).fittingSize

    #expect(size == CGSize(width: StatusLineGauge.styleSide, height: StatusLineGauge.styleSide))
  }

  /// A production change that fails this test: the center of the gauge of
  /// the status bar shows the percentage with no percent sign (the user,
  /// 2026-12-02).
  @Test func theCenterTextHasThePercentSign() {
    let locale = Locale(identifier: "en_US")

    #expect([0, 45, 100].map { StatusLineGauge.centerText(percentage: $0, locale: locale) } == ["0%", "45%", "100%"])
  }

  /// A production change that fails this test: the center of the gauge
  /// shows "0%" before the first `usage` update (the user, 2026-12-03:
  /// "clearly wrong" on a forked session whose real use is 8%).
  @Test func theCenterOfAGaugeWithNoUsageHasNoText() {
    #expect(StatusLineGauge.centerText(percentage: nil, locale: Locale(identifier: "en_US")) == nil)
  }

  /// The styles of a gauge run, each with the color that its arc must
  /// have: no color for the primary color of the theme, a role, and each
  /// kind of terminal color.
  nonisolated static let arcStyles: [(StatusLineStyle, StatusLineStyle.Color?)] = [
    (.plain, nil), ("secondary", .role(.secondary)), ("accent", .role(.accent)), ("blue", .ansi(.blue)),
    ("bright_purple", .ansi(.brightPurple)), ("green", .ansi(.green)), ("red", .ansi(.red)),
  ]

  /// A production change that fails this test: the arc ignores the style
  /// of the gauge run, or has a fixed color, such as the green, yellow and
  /// red scale of before (the user, 2026-12-08: "let's use the theme color
  /// gradient and not r y g").
  @Test(arguments: arcStyles) func theArcIsAGradientOfTheColorOfTheStyle(
    style: StatusLineStyle, color: StatusLineStyle.Color?
  ) {
    let stops = StatusLineGauge.arcStops(for: style)

    #expect(stops.map(\.color) == [color, color])
    #expect(stops.map(\.location) == [0, 1])
    #expect(stops.map(\.opacity) == [StatusLineText.dimmedOpacity, 1])
  }

  /// A production change that fails this test: a style that is not red,
  /// yellow or green gives an arc with a red, yellow or green stop.
  @Test(arguments: ["secondary", "accent", "blue", StatusLineStyle.plain] as [StatusLineStyle])
  func theArcOfAThemeColorHasNoRedYellowOrGreenStop(style: StatusLineStyle) {
    let traffic: Set<StatusLineStyle.Color?> = [
      .ansi(.red), .ansi(.yellow), .ansi(.green), .ansi(.brightRed), .ansi(.brightYellow), .ansi(.brightGreen),
    ]

    #expect(StatusLineGauge.arcStops(for: style).allSatisfy { !traffic.contains($0.color) })
  }

  /// A production change that fails this test: a dimmed gauge run has an
  /// arc at the full opacity, and not dimmed as a dimmed text run is.
  @Test func theArcOfADimmedStyleIsDimmed() {
    let dimmed = StatusLineText.dimmedOpacity

    let stops = StatusLineGauge.arcStops(for: "dimmed blue")

    #expect(stops.map(\.color) == [.ansi(.blue), .ansi(.blue)])
    #expect(stops.map(\.opacity) == [dimmed * dimmed, dimmed])
  }

  /// The bytes of a picture of a full gauge run in a style, in sRGB with
  /// 4 bytes for each pixel. `ImageRenderer` draws the picture with no
  /// window.
  ///
  /// - Parameter style: The style of the gauge run.
  /// - Returns: The bytes of the picture.
  static func gaugePicture(style: StatusLineStyle) throws -> [UInt8] {
    let renderer = ImageRenderer(content: StatusLineText(spans: [.gauge(fraction: StatusLineSpan.fullGauge, style)]))
    renderer.scale = 2
    let image = try #require(renderer.cgImage)
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
        bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return bytes
  }

  /// A production change that fails this test: the gauge row does not give
  /// the color of the style of the gauge run to the arc, so a blue gauge
  /// and a red gauge have the same picture.
  @Test func theGaugeRowDrawsTheArcInTheColorOfTheStyle() throws {
    let blue = try Self.gaugePicture(style: "blue")
    let red = try Self.gaugePicture(style: "red")

    #expect(blue.count == red.count)
    #expect(blue != red)
  }

  /// A production change that fails this test: the gauge row puts the text
  /// runs after a gauge into the text before it, so the order of the line
  /// changes.
  @Test func theSegmentsKeepTheOrderOfTheRuns() {
    let spans: [StatusLineSpan] = [
      .text("A", .plain), .gauge(fraction: 0.5, "green"), .text(" ", .plain), .text("B", .plain),
    ]

    let segments = StatusLineGaugeSegment.segments(of: spans)

    #expect(
      segments == [
        .text([.text("A", .plain)]), .gauge(fraction: 0.5, percentage: 50, style: "green"),
        .text([.text(" ", .plain), .text("B", .plain)]),
      ])
  }
}
