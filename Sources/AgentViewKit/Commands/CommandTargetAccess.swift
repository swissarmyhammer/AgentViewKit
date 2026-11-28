import EditorCommands

/// The one way a kit command reaches the target that it holds weakly.
///
/// EditorKit asks a command for its availability and runs it off the main
/// actor (`nonisolated`), and it does so on the main thread, so a command
/// reads its target, a main actor object, through
/// `MainActor.assumeIsolated`. A command whose target is gone is unavailable
/// with the reason of its kind, and its run declines. The thread command
/// (``AgentCommand``), the value command (``SetConfigValueCommand``) and the
/// attachment command (``AgentAttachmentCommand``) read their target here.
nonisolated enum CommandTargetAccess {
  /// The availability of a command at its live target.
  ///
  /// - Parameters:
  ///   - target: The target of the command, or `nil` when it is gone.
  ///   - unavailable: The availability of the command with no target.
  ///   - check: The availability at the live target.
  /// - Returns: `unavailable` with no target, otherwise the answer of
  ///   `check`.
  static func availability<Target: AnyObject & Sendable>(
    at target: Target?, unavailable: Availability, _ check: @MainActor (Target) -> Availability
  ) -> Availability {
    read(at: target, absent: unavailable, check)
  }

  /// Runs a command at its live target.
  ///
  /// - Parameters:
  ///   - target: The target of the command, or `nil` when it is gone.
  ///   - perform: The run at the live target.
  /// - Returns: `false` with no target, otherwise the answer of `perform`.
  static func run<Target: AnyObject & Sendable>(at target: Target?, _ perform: @MainActor (Target) -> Bool) -> Bool {
    read(at: target, absent: false, perform)
  }

  /// Reads a value at the live target of a command, such as the check state
  /// of a choice (`CommandDefinition.isOn`).
  ///
  /// - Parameters:
  ///   - target: The target of the command, or `nil` when it is gone.
  ///   - absent: The value with no target.
  ///   - body: The read at the live target.
  /// - Returns: `absent` with no target, otherwise the answer of `body`.
  static func read<Target: AnyObject & Sendable, Value: Sendable>(
    at target: Target?, absent: Value, _ body: @MainActor (Target) -> Value
  ) -> Value {
    MainActor.assumeIsolated {
      guard let target else { return absent }
      return body(target)
    }
  }
}
