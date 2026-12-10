import EditorCommands
import Foundation

// The commands of the microphone button of the composer
// (``SpeechInputButton``, cards ^y9b0k3f and ^hntajd7). The button adds them
// at its own scope (`agentControl:prompt-mic`):
//
// | Command | Id | Available |
// | --- | --- | --- |
// | Start Dictation / Stop Dictation | `agent.toggleDictation` | while the person did not deny the permission |
// | Open Privacy Settings… | `agent.openPrivacySettings` | while the person denied the permission |
//
// While the permission is denied, the button runs Open Privacy Settings…,
// the way out that the HIG asks for: it opens the Speech Recognition pane of
// Privacy & Security in System Settings.

extension CommandID {
  /// `agent.toggleDictation`: Start Dictation, or Stop Dictation while a
  /// session runs.
  static let toggleDictation = CommandID(AgentCommandVerb.idPrefix + "toggleDictation")

  /// `agent.openPrivacySettings`: Open Privacy Settings…. It opens the
  /// settings where the person allows speech recognition.
  static let openPrivacySettings = CommandID(AgentCommandVerb.idPrefix + "openPrivacySettings")
}

/// The values of the dictation commands.
enum DictationCommands {
  /// The Speech Recognition pane of Privacy & Security in System Settings.
  static let speechRecognitionSettings = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition")
    ?? URL(filePath: "/System/Applications/System Settings.app")

  /// The title of Start Dictation.
  static var startTitle: String { String(localized: "Start Dictation", bundle: .module) }

  /// The title of Stop Dictation.
  static var stopTitle: String { String(localized: "Stop Dictation", bundle: .module) }

  /// The title of Open Privacy Settings….
  static var openPrivacySettingsTitle: String { String(localized: "Open Privacy Settings…", bundle: .module) }
}

extension CommandDefinition {
  /// The definition of Start Dictation / Stop Dictation
  /// (`agent.toggleDictation`).
  ///
  /// The title and the symbol follow the state of the button when the
  /// definition is made, so the button adds a new definition when a
  /// session starts or ends.
  ///
  /// - Parameters:
  ///   - isRecording: Tells if a session runs.
  ///   - isAvailable: Tells if the person did not deny the permission.
  ///   - toggle: Starts a session, or stops the session that runs.
  /// - Returns: The definition.
  static func toggleDictation(
    isRecording: @escaping @MainActor () -> Bool, isAvailable: @escaping @MainActor () -> Bool,
    _ toggle: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    let recording = isRecording()
    return .kitAction(
      KitCommandPresentation(
        id: .toggleDictation, title: recording ? DictationCommands.stopTitle : DictationCommands.startTitle,
        icon: recording ? AgentSymbol.listening : AgentSymbol.microphone),
      unavailable: .dictationNotAllowed, isAvailable: isAvailable, toggle)
  }

  /// The definition of Open Privacy Settings… (`agent.openPrivacySettings`).
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the person denied the permission.
  ///   - open: Opens a URL, such as the `openURL` action of the
  ///     environment.
  /// - Returns: The definition. It opens
  ///   ``DictationCommands/speechRecognitionSettings``.
  static func openPrivacySettings(
    isAvailable: @escaping @MainActor () -> Bool, _ open: @escaping @MainActor (URL) -> Void
  ) -> CommandDefinition {
    .kitAction(
      KitCommandPresentation(
        id: .openPrivacySettings, title: DictationCommands.openPrivacySettingsTitle,
        icon: AgentSymbol.microphoneUnavailable),
      unavailable: .dictationAllowed, isAvailable: isAvailable
    ) { open(DictationCommands.speechRecognitionSettings) }
  }
}

nonisolated extension Availability {
  /// The availability of Start Dictation while the person denied the
  /// permission.
  static var dictationNotAllowed: Availability {
    .unavailable(
      reason: String(
        localized: "Dictation is not allowed. Allow speech recognition in Privacy & Security settings.",
        bundle: .module))
  }

  /// The availability of Open Privacy Settings… while dictation is allowed.
  static var dictationAllowed: Availability {
    .unavailable(reason: String(localized: "Dictation is allowed.", bundle: .module))
  }
}
