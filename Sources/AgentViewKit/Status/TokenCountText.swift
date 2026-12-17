import Foundation

/// The one rule that writes a count of tokens, for every place of the kit
/// that shows one: the title and the legend of the context chart, the text
/// beside the usage ring, the tooltip and the accessibility value of the
/// status bar gauge, and the token rows of the inspector.
///
/// The rule:
/// - Below 1,000 the count is the plain number: `999`.
/// - A count that is a whole multiple of 1,024 is the multiple, with `K`:
///   32,768 is `32K`, 65,536 is `64K`, 131,072 is `128K`. Such a count is
///   the size of a context window, which a person knows by that name.
/// - Any other count is rounded to the nearest thousand, halves away from
///   zero, with `K`: 64,000 is `64K`, 200,000 is `200K`, 48,213 is `48K`,
///   1,500 is `2K`.
/// - From 1,000,000 up the count is in millions, with `M`, to one decimal:
///   1,048,576 is `1M`, 1,500,000 is `1.5M`. A whole multiple of 1,048,576
///   is the multiple: 2,097,152 is `2M`.
/// - The boundary: a count that comes to 1,000 thousand or more is written in
///   millions, so 999,500 is `1M` and never `1,000K`.
/// - A negative count, which a part of a breakdown can be, is written with
///   a minus sign before the text of its size: -500 is `-500`, -48,213 is
///   `-48K`.
///
/// The number is in the format of the locale, so the decimal mark of
/// `1.5M` follows it. The `K` and `M` stay as they are.
public enum TokenCountText {
  /// The size of a binary thousand.
  private static let binaryThousand = 1_024
  /// The size of a decimal thousand.
  private static let thousand = 1_000
  /// The size of a tenth of a million.
  private static let tenthOfMillion = 100_000
  /// How many tenths make a whole.
  private static let tenthsPerWhole = 10.0
  /// The unit is halved to find where a remainder rounds up.
  private static let half = 2

  /// The text of a count of tokens.
  ///
  /// - Parameters:
  ///   - count: The count of tokens.
  ///   - locale: The locale of the number format.
  /// - Returns: The text, such as `32K`, `200K` or `1.5M`.
  public static func text(_ count: Int, locale: Locale = .current) -> String {
    if count < 0 { return "-" + text(-max(count, -Int.max), locale: locale) }
    guard count >= thousand else { return plain(count, locale: locale) }
    let thousands = count.isMultiple(of: binaryThousand) ? count / binaryThousand : rounded(count, to: thousand)
    if thousands >= thousand { return millions(count, locale: locale) }
    return plain(thousands, locale: locale) + "K"
  }

  /// The count divided by `unit` and rounded to the nearest whole, halves up,
  /// without the overflow of adding half a unit to a count near `Int.max`.
  private static func rounded(_ count: Int, to unit: Int) -> Int {
    let (quotient, remainder) = count.quotientAndRemainder(dividingBy: unit)
    return remainder >= unit - unit / half ? quotient + 1 : quotient
  }

  /// A whole number in the format of the locale.
  private static func plain(_ value: Int, locale: Locale) -> String {
    value.formatted(.number.locale(locale))
  }

  /// The count in millions, to one decimal.
  private static func millions(_ count: Int, locale: Locale) -> String {
    let binaryMillion = binaryThousand * binaryThousand
    if count.isMultiple(of: binaryMillion) { return plain(count / binaryMillion, locale: locale) + "M" }
    let tenths = rounded(count, to: tenthOfMillion)
    let value = Double(tenths) / tenthsPerWhole
    return value.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + "M"
  }
}
