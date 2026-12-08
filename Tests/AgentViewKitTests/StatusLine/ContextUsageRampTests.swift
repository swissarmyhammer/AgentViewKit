import AppKit
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// The monochromatic ramp of the theme accent that colors the part sectors
/// of the donut of the context use popover (Testudo D228).
///
/// Each test computes the WCAG relative luminance from the sRGB components
/// of the resolved colors, so no test needs a view or a window.
@Suite struct ContextUsageRampTests {
  /// The two color schemes of the popover.
  nonisolated static let schemes: [ColorScheme] = [.light, .dark]

  /// The largest step count of the tests: one step for each of the eight
  /// known parts of a breakdown and one unknown part.
  nonisolated static let largestCount = 9

  /// The step counts of the tests: one step to ``largestCount`` steps.
  nonisolated static let counts = Array(1...largestCount)

  /// Accent colors to make a ramp of: the system blue, an orange and a pale
  /// green.
  static let accents: [Color.Resolved] = [
    Color.Resolved(red: 0, green: 0.478, blue: 1),
    Color.Resolved(red: 1, green: 0.584, blue: 0),
    Color.Resolved(red: 0.6, green: 0.9, blue: 0.6),
  ]

  /// The WCAG minimum contrast of a graphical object against its
  /// background (success criterion 1.4.11).
  static let minimumBackgroundContrast = 3.0

  /// The minimum contrast between two neighbor steps.
  static let minimumNeighborContrast = 1.15

  /// The largest change of the hue of a step from the hue of the accent, as
  /// a fraction of the color wheel. The rounding of the components gives a
  /// small change.
  static let hueTolerance = 0.01

  /// The largest change of the luminance of a step from its aim. The
  /// rounding of the components gives a small change.
  static let luminanceTolerance = 0.005

  /// The light backgrounds of a popover: white and a light gray, darker than
  /// the popover material of macOS.
  static let lightBackgrounds = [1.0, 0.88].map { Color.Resolved(red: Float($0), green: Float($0), blue: Float($0)) }

  /// The dark backgrounds of a popover: black and a dark gray, lighter than
  /// the popover material of macOS.
  static let darkBackgrounds = [0.0, 0.227].map { Color.Resolved(red: Float($0), green: Float($0), blue: Float($0)) }

  /// The WCAG relative luminance of a color.
  ///
  /// - Parameter color: The color.
  /// - Returns: The luminance, from 0 (black) to 1 (white).
  static func luminance(_ color: Color.Resolved) -> Double {
    let linear = [color.red, color.green, color.blue].map { component -> Double in
      let value = Double(component)
      return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
  }

  /// The WCAG contrast ratio of two colors.
  ///
  /// - Parameters:
  ///   - first: The first color.
  ///   - second: The second color.
  /// - Returns: The ratio, 1 or more.
  static func contrast(_ first: Color.Resolved, _ second: Color.Resolved) -> Double {
    let values = [luminance(first), luminance(second)].sorted()
    return (values[1] + 0.05) / (values[0] + 0.05)
  }

  /// The HSB hue of a color, as a fraction of the color wheel.
  ///
  /// - Parameter color: The color.
  /// - Returns: The hue.
  static func hue(_ color: Color.Resolved) -> Double {
    var hue: CGFloat = 0
    NSColor(srgbRed: CGFloat(color.red), green: CGFloat(color.green), blue: CGFloat(color.blue), alpha: 1)
      .getHue(&hue, saturation: nil, brightness: nil, alpha: nil)
    return Double(hue)
  }

  /// The backgrounds of a color scheme.
  ///
  /// - Parameter scheme: The color scheme.
  /// - Returns: The backgrounds.
  static func backgrounds(of scheme: ColorScheme) -> [Color.Resolved] {
    scheme == .dark ? darkBackgrounds : lightBackgrounds
  }

  /// Each ramp of the tests: each accent, each scheme and each count.
  static var ramps: [[Color.Resolved]] {
    accents.flatMap { accent in
      schemes.flatMap { scheme in
        counts.map { ContextUsageRamp.colors(of: accent, count: $0, scheme: scheme) }
      }
    }
  }

  /// A production change that fails this test: a ramp does not have one
  /// step for each part.
  @Test(arguments: counts) func aRampHasOneStepForEachPart(count: Int) {
    #expect(ContextUsageRamp.colors(of: Self.accents[0], count: count, scheme: .light).count == count)
  }

  /// A production change that fails this test: the steps of a ramp do not
  /// go from the darkest to the lightest, or two steps are the same.
  @Test func theStepsGoFromTheDarkestToTheLightest() {
    for ramp in Self.ramps {
      let luminances = ramp.map(Self.luminance)
      #expect(zip(luminances, luminances.dropFirst()).allSatisfy { $0 < $1 }, "\(luminances)")
    }
  }

  /// A production change that fails this test: two neighbor steps are too
  /// close to tell apart.
  @Test func eachStepHasContrastWithItsNeighbor() {
    for ramp in Self.ramps {
      for (darker, lighter) in zip(ramp, ramp.dropFirst()) {
        #expect(Self.contrast(darker, lighter) >= Self.minimumNeighborContrast)
      }
    }
  }

  /// A production change that fails this test: the neighbor contrast that
  /// the arc of the gauge uses (``ContextUsageRamp/neighborContrast``) is
  /// more than the contrast of two neighbor steps of a ramp of the largest
  /// step count in a scheme, or the ramp has another largest step count.
  @Test(arguments: schemes) func theNeighborContrastIsTheContrastOfTheLargestRamp(scheme: ColorScheme) {
    let luminances = ContextUsageRamp.luminances(
      of: Self.accents[0], count: ContextUsageRamp.largestStepCount, scheme: scheme)
    let flare = ContextUsageRamp.flare

    let ratios = zip(luminances, luminances.dropFirst()).map { ($1 + flare) / ($0 + flare) }

    #expect(ContextUsageRamp.largestStepCount == Self.largestCount)
    #expect(ratios.allSatisfy { $0 >= ContextUsageRamp.neighborContrast - Self.ratioTolerance }, "\(ratios)")
  }

  /// The tolerance of a test of a ratio of two `Double` luminances: the
  /// rounding of `pow` and of the division of the ramp.
  static let ratioTolerance = 1e-9

  /// A production change that fails this test: a step has less than the
  /// WCAG contrast of a graphical object against the popover background,
  /// in the light or the dark scheme.
  @Test(arguments: schemes) func eachStepHasContrastWithTheBackground(scheme: ColorScheme) {
    for accent in Self.accents {
      for count in Self.counts {
        for step in ContextUsageRamp.colors(of: accent, count: count, scheme: scheme) {
          for background in Self.backgrounds(of: scheme) {
            #expect(Self.contrast(step, background) >= Self.minimumBackgroundContrast)
          }
        }
      }
    }
  }

  /// A production change that fails this test: a step changes the hue of
  /// the accent, and not only its lightness.
  @Test func eachStepKeepsTheHueOfTheAccent() {
    for accent in Self.accents {
      for step in ContextUsageRamp.colors(of: accent, count: Self.largestCount, scheme: .light) {
        #expect(abs(Self.hue(step) - Self.hue(accent)) <= Self.hueTolerance)
      }
    }
  }

  /// A production change that fails this test: a ramp of one step is not
  /// the accent itself when the accent has the contrast of the scheme.
  @Test func aRampOfOneStepIsTheAccent() throws {
    let accent = Self.accents[0]

    let step = try #require(ContextUsageRamp.colors(of: accent, count: 1, scheme: .light).first)

    #expect(abs(Self.luminance(step) - Self.luminance(accent)) <= Self.luminanceTolerance)
  }
}
