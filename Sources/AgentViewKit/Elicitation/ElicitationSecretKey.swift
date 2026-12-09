/// The rule that tells whether the property name of an elicitation field
/// names a secret, such as `apiKey`, `password` or `authTokens`.
///
/// The rule is the word rule of EditorKit's `SecretFieldNames` (in
/// EditorTestSupport, which a library cannot link). A test of the kit
/// compares the two rules, so they stay the same.
///
/// ``ElicitationTextField/secrecy(key:isSensitive:)`` gives EditorKit's
/// `credential` secrecy to the field of a key that names a secret.
public nonisolated enum ElicitationSecretKey {
  /// The words that name a secret. A word of a key that is one of them, or
  /// that ends in one of them (`apikey`, `authtoken`), names a secret.
  public static let secretWords = ["token", "key", "secret", "password"]

  /// The plural ending of a word: `apiKeys` names a secret as `apiKey` does.
  private static let pluralEnding = "s"

  /// Whether `key` names a secret: one of its words (``words(of:)``), with
  /// no plural ending, is a word of ``secretWords``, or ends in one.
  ///
  /// - Parameter key: The property name of a field.
  /// - Returns: Whether the key names a secret.
  public static func namesSecret(_ key: String) -> Bool {
    words(of: key).contains { word in
      let singular = word.hasSuffix(pluralEnding) ? String(word.dropLast()) : word
      return secretWords.contains { singular.hasSuffix($0) }
    }
  }

  /// The words of `key`, in lowercase: the parts between the characters
  /// that are not letters or digits. Each part splits again where a
  /// lowercase letter or a digit meets an uppercase letter, and where an
  /// acronym meets a capitalized word (`APIKey` gives `api` and `key`).
  ///
  /// - Parameter key: The property name of a field.
  /// - Returns: The words.
  static func words(of key: String) -> [String] {
    key.split { !$0.isLetter && !$0.isNumber }.flatMap { camelWords(of: Array($0)) }
      .map { $0.lowercased() }
  }

  /// The words of one part of a key, split at each camel-case boundary.
  ///
  /// - Parameter part: The characters of the part, all letters or digits.
  /// - Returns: The words, in their case.
  private static func camelWords(of part: [Character]) -> [String] {
    let starts = part.indices.filter { $0 == 0 || startsWord(at: $0, in: part) }
    return zip(starts, starts.dropFirst() + [part.count]).map { String(part[$0..<$1]) }
  }

  /// Whether a new word starts at `index` of `part`: an uppercase letter
  /// after a lowercase letter or a digit, or an uppercase letter that ends
  /// an acronym because a lowercase letter follows it.
  ///
  /// - Parameters:
  ///   - index: An index of `part` after its start.
  ///   - part: The characters of a part of a key.
  /// - Returns: Whether a word starts there.
  private static func startsWord(at index: Int, in part: [Character]) -> Bool {
    let character = part[index]
    let previous = part[index - 1]
    guard character.isUppercase else { return false }
    if previous.isLowercase || previous.isNumber { return true }
    let next = index + 1 < part.count ? part[index + 1] : nil
    return previous.isUppercase && next?.isLowercase == true
  }
}
