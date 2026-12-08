import Foundation
import SwiftUI

/// The monochromatic ramp of the theme accent that colors the part sectors
/// of the donut of the context use popover (Testudo D228).
///
/// Each step is the accent with another lightness and the same hue: a shade
/// (the accent mixed with black) or a tint (the accent mixed with white),
/// in sRGB. Step 0 is the darkest, for the largest part, and the last step
/// is the lightest, for the smallest part.
///
/// The steps are at equal contrast ratios between a darkest and a lightest
/// WCAG relative luminance of the color scheme. Each luminance in that
/// range has a contrast of 3:1 or more (WCAG 1.4.11, graphical objects)
/// against the popover background of the scheme, with a small margin. Thus
/// each step shows against the background, and two neighbor steps have the
/// same contrast between them. The range of each scheme gives a contrast of
/// ``neighborContrast`` or more between neighbor steps up to
/// ``largestStepCount`` steps, one for each known part and one unknown
/// part. More steps share the same range, so their
/// neighbor contrast is less.
///
/// A ramp of one step, the used tokens of a use with no breakdown, is the
/// accent itself, with its luminance kept in the range of the scheme.
enum ContextUsageRamp {
  /// The WCAG contrast ratio that each step has against the popover
  /// background: the 3:1 of WCAG 1.4.11, with a margin, so the rounding of
  /// the components never takes a step under 3:1.
  static let backgroundContrast = 3.05

  /// The WCAG relative luminance of the darkest popover background of the
  /// light scheme: a gray of 0.88 in sRGB, darker than the popover material
  /// of macOS. The value also limits the header glass and the composer
  /// capsule glass, where the arc of the context gauge shows
  /// (``StatusLineGauge/arcStops(of:scheme:)``).
  static let lightBackgroundLuminance = 0.745

  /// The WCAG relative luminance of the lightest popover background of the
  /// dark scheme: a gray of 0.227 in sRGB, lighter than the popover
  /// material of macOS. The value also limits the header glass and the
  /// composer capsule glass, where the arc of the context gauge shows
  /// (``StatusLineGauge/arcStops(of:scheme:)``).
  static let darkBackgroundLuminance = 0.042

  /// The luminance of the darkest step of the light scheme. The step keeps
  /// a trace of the hue, so it does not read as black.
  static let lightDarkestLuminance = 0.02

  /// The luminance of the lightest step of the dark scheme. The step keeps
  /// a trace of the hue, so it does not read as white.
  static let darkLightestLuminance = 0.85

  /// The constant that WCAG adds to each luminance of a contrast ratio.
  static let flare = 0.05

  /// The largest step count of a ramp of the popover: one step for each
  /// known part of a breakdown (``ContextBreakdown/knownPartNames``) and
  /// one unknown part.
  static let largestStepCount = ContextBreakdown.knownPartNames.count + 1

  /// The WCAG contrast ratio of two neighbor steps of a ramp of
  /// ``largestStepCount`` steps, in the color scheme with the narrower
  /// range. The source is the ramp of the context use popover: its ranges
  /// (``luminanceRange(of:)``) and its step count. A ramp of fewer steps
  /// has more contrast between neighbor steps.
  static let neighborContrast = min(
    neighborContrast(of: .light, count: largestStepCount), neighborContrast(of: .dark, count: largestStepCount))

  /// The WCAG contrast ratio of two neighbor steps of a ramp.
  ///
  /// - Parameters:
  ///   - scheme: The color scheme of the ramp.
  ///   - count: The number of steps, 2 or more.
  /// - Returns: The contrast ratio, the same for each two neighbor steps.
  static func neighborContrast(of scheme: ColorScheme, count: Int) -> Double {
    let range = luminanceRange(of: scheme)
    return pow((range.upperBound + flare) / (range.lowerBound + flare), 1 / Double(count - 1))
  }

  /// The number of halvings of the search for the mix of a luminance. Each
  /// halving halves the error, so the mix is exact to the precision of the
  /// components.
  static let searchSteps = 40

  /// The coefficients of the WCAG relative luminance of linear sRGB.
  private static let luminanceWeights = (red: 0.2126, green: 0.7152, blue: 0.0722)

  /// The largest sRGB component that decodes with the linear part of the
  /// sRGB curve.
  private static let linearLimit = 0.04045

  /// The slope of the linear part of the sRGB curve.
  private static let linearSlope = 12.92

  /// The offset of the power part of the sRGB curve.
  private static let curveOffset = 0.055

  /// The exponent of the power part of the sRGB curve.
  private static let curveExponent = 2.4

  /// The colors of a ramp.
  ///
  /// - Parameters:
  ///   - accent: The accent of the theme, resolved in the environment of
  ///     the popover.
  ///   - count: The number of steps, one for each part sector.
  ///   - scheme: The color scheme of the popover.
  /// - Returns: `count` colors, the darkest first. An empty array for a
  ///   count of 0 or less.
  static func colors(of accent: Color.Resolved, count: Int, scheme: ColorScheme) -> [Color.Resolved] {
    luminances(of: accent, count: count, scheme: scheme).map { color(of: accent, luminance: $0) }
  }

  /// The aim luminance of each step of a ramp.
  ///
  /// - Parameters:
  ///   - accent: The accent of the theme.
  ///   - count: The number of steps.
  ///   - scheme: The color scheme of the popover.
  /// - Returns: `count` luminances, the darkest first, at equal contrast
  ///   ratios over the range of the scheme. One step is the luminance of
  ///   the accent, kept in the range.
  static func luminances(of accent: Color.Resolved, count: Int, scheme: ColorScheme) -> [Double] {
    let range = luminanceRange(of: scheme)
    guard count > 1 else {
      return count == 1 ? [min(max(luminance(of: accent), range.lowerBound), range.upperBound)] : []
    }
    let ratio = (range.upperBound + flare) / (range.lowerBound + flare)
    return (0..<count).map { step in
      (range.lowerBound + flare) * pow(ratio, Double(step) / Double(count - 1)) - flare
    }
  }

  /// The luminance range of the steps of a color scheme.
  ///
  /// - Parameter scheme: The color scheme of the popover.
  /// - Returns: For the light scheme, from ``lightDarkestLuminance`` to the
  ///   lightest luminance with ``backgroundContrast`` against the light
  ///   background. For the dark scheme, from the darkest luminance with
  ///   ``backgroundContrast`` against the dark background to
  ///   ``darkLightestLuminance``.
  static func luminanceRange(of scheme: ColorScheme) -> ClosedRange<Double> {
    switch scheme {
    case .dark: ((darkBackgroundLuminance + flare) * backgroundContrast - flare)...darkLightestLuminance
    case .light: lightRange
    // A scheme that SwiftUI adds later gets the range of the light scheme,
    // the default appearance of macOS.
    @unknown default: lightRange
    }
  }

  /// The luminance range of the steps of the light scheme.
  private static var lightRange: ClosedRange<Double> {
    lightDarkestLuminance...((lightBackgroundLuminance + flare) / backgroundContrast - flare)
  }

  /// The accent with another luminance and the same hue.
  ///
  /// The mix goes from black (-1) through the accent (0) to white (1), and
  /// its luminance grows with the mix, so a search by halves finds the mix
  /// of the luminance.
  ///
  /// - Parameters:
  ///   - accent: The accent of the theme.
  ///   - target: The aim luminance.
  /// - Returns: The shade or the tint of the accent with the luminance.
  static func color(of accent: Color.Resolved, luminance target: Double) -> Color.Resolved {
    let base = components(of: accent)
    var bounds = (low: -1.0, high: 1.0)
    for _ in 0..<searchSteps {
      let middle = (bounds.low + bounds.high) / 2
      if luminance(of: mixed(base, by: middle)) < target {
        bounds.low = middle
      } else {
        bounds.high = middle
      }
    }
    let mix = mixed(base, by: (bounds.low + bounds.high) / 2)
    return Color.Resolved(red: Float(mix[0]), green: Float(mix[1]), blue: Float(mix[2]))
  }

  /// The WCAG relative luminance of a color.
  ///
  /// - Parameter color: The color.
  /// - Returns: The luminance, from 0 (black) to 1 (white).
  static func luminance(of color: Color.Resolved) -> Double {
    luminance(of: components(of: color))
  }

  /// The sRGB components of a color, each kept in 0...1.
  ///
  /// - Parameter color: The color.
  /// - Returns: The red, the green and the blue component.
  private static func components(of color: Color.Resolved) -> [Double] {
    [color.red, color.green, color.blue].map { min(max(Double($0), 0), 1) }
  }

  /// The components of a shade or a tint.
  ///
  /// - Parameters:
  ///   - base: The sRGB components of the accent.
  ///   - mix: From -1 (black) through 0 (the accent) to 1 (white).
  /// - Returns: The mixed components. A mix with black or white in sRGB
  ///   keeps the hue of the accent.
  private static func mixed(_ base: [Double], by mix: Double) -> [Double] {
    mix < 0 ? base.map { $0 * (1 + mix) } : base.map { $0 + (1 - $0) * mix }
  }

  /// The WCAG relative luminance of sRGB components.
  ///
  /// - Parameter components: The red, the green and the blue component.
  /// - Returns: The luminance.
  private static func luminance(of components: [Double]) -> Double {
    let linear = components.map(linearized)
    return luminanceWeights.red * linear[0] + luminanceWeights.green * linear[1]
      + luminanceWeights.blue * linear[2]
  }

  /// The linear value of an sRGB component.
  ///
  /// - Parameter component: The component, in 0...1.
  /// - Returns: The linear value.
  private static func linearized(_ component: Double) -> Double {
    component <= linearLimit
      ? component / linearSlope : pow((component + curveOffset) / (1 + curveOffset), curveExponent)
  }
}
