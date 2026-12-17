import Foundation
import Testing

@testable import AgentViewKit

/// The one rule that writes a count of tokens (``TokenCountText``).
@Suite struct TokenCountTextTests {
  /// The locale of the number format of the texts.
  static let locale = Locale(identifier: "en_US")

  @Test(arguments: [
    (32_768, "32K"), (65_536, "64K"), (131_072, "128K"), (1_048_576, "1M"), (1_024, "1K"), (2_048, "2K"),
  ])
  func aWholeMultipleOf1024IsDividedBy1024(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  @Test(arguments: [(64_000, "64K"), (200_000, "200K"), (48_213, "48K"), (1_000, "1K"), (1_500, "2K"), (1_499, "1K")])
  func anyOtherCountIsToTheNearestThousand(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  @Test(arguments: [(0, "0"), (1, "1"), (999, "999")])
  func aCountBelowOneThousandIsThePlainNumber(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  @Test(arguments: [
    (1_000_000, "1M"), (1_500_000, "1.5M"), (2_097_152, "2M"), (3_250_000, "3.3M"), (12_000_000, "12M"),
  ])
  func aMillionOrMoreIsInMillionsToOneDecimal(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  /// A production change that fails this test: a count just under a million
  /// is written `1,000K`.
  @Test(arguments: [(999_499, "999K"), (999_500, "1M"), (999_999, "1M"), (1_047_552, "1M")])
  func theCountsAroundOneMillionNeverReadOneThousandK(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  @Test(arguments: [(-1, "-1"), (-500, "-500"), (-48_213, "-48K")])
  func aNegativeCountKeepsItsSign(count: Int, text: String) {
    #expect(TokenCountText.text(count, locale: Self.locale) == text)
  }

  @Test func theLargestIntegerDoesNotTrap() {
    #expect(!TokenCountText.text(Int.max, locale: Self.locale).isEmpty)
  }

  @Test func theSmallestIntegerDoesNotTrap() {
    #expect(TokenCountText.text(Int.min, locale: Self.locale).hasPrefix("-"))
  }

  @Test func theDecimalMarkFollowsTheLocale() {
    #expect(TokenCountText.text(1_500_000, locale: Locale(identifier: "de_DE")) == "1,5M")
  }
}
