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

  /// The WCAG contrast ratio of two relative luminances.
  ///
  /// - Parameters:
  ///   - first: One luminance.
  ///   - second: The other luminance.
  /// - Returns: The ratio, 1 or more.
  static func contrast(_ first: Double, _ second: Double) -> Double {
    (max(first, second) + ContextUsageRamp.flare) / (min(first, second) + ContextUsageRamp.flare)
  }

  /// The theme color of a role, as a gauge run of that role has it,
  /// resolved in a color scheme.
  ///
  /// - Parameters:
  ///   - role: The role: secondary or tertiary.
  ///   - scheme: The color scheme.
  /// - Returns: The resolved color.
  static func roleColor(_ role: StatusLineStyle.Role, scheme: ColorScheme) -> Color.Resolved {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    let secondary = environment.themeSecondary
    let color = role == .tertiary ? secondary.opacity(StatusLineText.dimmedOpacity) : secondary
    return color.resolve(in: environment)
  }

  /// The roles of the tests of the start of the arc, in each color scheme.
  nonisolated static let roleSchemes: [(StatusLineStyle.Role, ColorScheme)] = [
    (.secondary, .light), (.secondary, .dark), (.tertiary, .light), (.tertiary, .dark),
  ]

  /// A production change that fails this test: the start of the arc is the
  /// theme color at a fixed opacity, with a contrast under the 3:1 of WCAG
  /// 1.4.11 against the background (the review of c873bbcc).
  @Test(arguments: roleSchemes) func theStartOfTheArcHasAContrastOfThreeToOne(
    role: StatusLineStyle.Role, scheme: ColorScheme
  ) throws {
    let background = Self.backgroundLuminance(scheme)

    let start = try #require(StatusLineGauge.arcStops(of: Self.roleColor(role, scheme: scheme), scheme: scheme).first)

    #expect(start.location == 0)
    #expect(Self.contrast(ContextUsageRamp.luminance(of: start.color), background) >= 3)
  }

  /// A color of each scheme with a contrast of 3:1 or more against the
  /// background of the scheme: a blue for the light scheme and a light blue
  /// for the dark scheme.
  nonisolated static let colorsInRange: [(ColorScheme, Color.Resolved)] = [
    (.light, Color.Resolved(red: 0.1, green: 0.3, blue: 0.9)),
    (.dark, Color.Resolved(red: 0.4, green: 0.6, blue: 1.0)),
  ]

  /// A production change that fails this test: the end of the arc is not
  /// the theme color of the gauge run, such as a fixed color, for a color
  /// that already has 3:1 against the background.
  @Test(arguments: colorsInRange) func theEndOfTheArcIsTheColorOfTheGauge(scheme: ColorScheme, color: Color.Resolved) {
    let stops = StatusLineGauge.arcStops(of: color, scheme: scheme)

    #expect(stops.map(\.location) == [0, 1])
    #expect(stops.last?.color == color)
  }

  /// The background luminance of a scheme.
  ///
  /// - Parameter scheme: The color scheme.
  /// - Returns: The luminance of ``ContextUsageRamp`` for the scheme.
  static func backgroundLuminance(_ scheme: ColorScheme) -> Double {
    scheme == .dark ? ContextUsageRamp.darkBackgroundLuminance : ContextUsageRamp.lightBackgroundLuminance
  }

  /// A color of each scheme with 3:1 against the background, but nearer to
  /// the start of the arc than one ramp step: a gray of luminance 0.19 in
  /// the light scheme, and a gray of luminance 0.25 in the dark scheme.
  nonisolated static let colorsNearTheStart: [(ColorScheme, Color.Resolved)] = [
    (.light, Color.Resolved(red: 0.473, green: 0.473, blue: 0.473)),
    (.dark, Color.Resolved(red: 0.537, green: 0.537, blue: 0.537)),
  ]

  /// The colors of the tests of the stops: a yellow in the light scheme and
  /// a navy in the dark scheme, with less than 3:1 against the background,
  /// the colors near the start, and a color in range for each scheme.
  nonisolated static let arcColors: [(ColorScheme, Color.Resolved)] =
    [
      (.light, Color.Resolved(red: 0.9, green: 0.8, blue: 0.1)),
      (.dark, Color.Resolved(red: 0.05, green: 0.05, blue: 0.3)),
    ] + colorsNearTheStart + colorsInRange

  /// A production change that fails this test: the end of the arc keeps a
  /// color with less than 3:1 against the background, the start is farther
  /// from the background than the end, so the arc goes backwards (the
  /// review of 5da6f340), or the start and the end are nearer than one ramp
  /// step (the review of 3d9a1101).
  @Test(arguments: arcColors) func bothStopsHaveThreeToOneAndTheStartIsNearerTheBackground(
    scheme: ColorScheme, color: Color.Resolved
  ) throws {
    let background = Self.backgroundLuminance(scheme)

    let stops = StatusLineGauge.arcStops(of: color, scheme: scheme)

    let contrasts = stops.map { Self.contrast(ContextUsageRamp.luminance(of: $0.color), background) }
    #expect(contrasts.allSatisfy { $0 >= 3 })
    let start = try #require(contrasts.first)
    let end = try #require(contrasts.last)
    #expect(start < end)
    #expect(max(start, end) / min(start, end) >= StatusLineGauge.arcStepContrast - Self.ratioTolerance)
  }

  /// The tolerance of a test of a contrast ratio: the stops have `Float`
  /// components, so a ratio can be a little under its exact value.
  static let ratioTolerance = 1e-6

  /// A production change that fails this test: the end of the arc keeps a
  /// color that is nearer to the start than one ramp step, so the start and
  /// the end are almost the same form (the review of 3d9a1101).
  @Test(arguments: colorsNearTheStart) func anEndNearTheStartMovesOneStepAway(
    scheme: ColorScheme, color: Color.Resolved
  ) {
    let stops = StatusLineGauge.arcStops(of: color, scheme: scheme)

    #expect(stops.last?.color != color)
  }

  /// A production change that fails this test: the start of the arc of a
  /// dimmed color is opaque while its end has the dimmed opacity, or the
  /// 3:1 of the color before its opacity is lost (the review of 5da6f340).
  @Test(arguments: arcColors) func theStopsOfADimmedColorHaveItsOpacity(
    scheme: ColorScheme, color: Color.Resolved
  ) {
    var dimmed = color
    dimmed.opacity = Float(StatusLineText.dimmedOpacity)
    let background = Self.backgroundLuminance(scheme)

    let stops = StatusLineGauge.arcStops(of: dimmed, scheme: scheme)

    #expect(stops.map(\.color.opacity) == [dimmed.opacity, dimmed.opacity])
    #expect(stops.allSatisfy { Self.contrast(ContextUsageRamp.luminance(of: $0.color), background) >= 3 })
  }

  /// A production change that fails this test: the start of the arc is not
  /// a form of the theme color of the gauge run, such as the green of the
  /// red-yellow-green scale of before (the user, 2026-12-08: "let's use
  /// the theme color gradient and not r y g"). A mix with black or white
  /// keeps the order of the red, the green and the blue component.
  @Test(arguments: [ColorScheme.light, .dark]) func theStartOfTheArcKeepsTheHueOfTheColor(scheme: ColorScheme) throws {
    let blue = Color.Resolved(red: 0.1, green: 0.3, blue: 0.9)

    let start = try #require(StatusLineGauge.arcStops(of: blue, scheme: scheme).first).color

    #expect(start.red < start.green)
    #expect(start.green < start.blue)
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

  /// A production change that fails this test: the gauge loses the
  /// opacity of a dimmed style, so a dimmed gauge and a gauge with all its
  /// color have the same picture.
  @Test func aDimmedGaugeHasAnotherPictureThanAFullGauge() throws {
    let full = try Self.gaugePicture(style: "blue")
    let dimmed = try Self.gaugePicture(style: "dimmed blue")

    #expect(full.count == dimmed.count)
    #expect(full != dimmed)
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
