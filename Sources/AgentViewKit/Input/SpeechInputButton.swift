import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import SwiftUI
import os

/// The microphone button of the composer (plan.md §9 D).
///
/// A press asks the ``SwiftUI/EnvironmentValues/speechTranscriber`` for
/// permission and starts a session. While the session runs, the button shows
/// the listening symbol, filled to the live input level of the microphone
/// (the variable value of EditorKit's `EditorButton`), its accessibility value
/// reads the level as a percentage, and the live transcript goes into the
/// composer text after the text that was there at the start. A second press
/// stops the session and keeps the text.
///
/// The button writes the text through
/// ``SwiftUI/EnvironmentValues/promptText``. The button is empty when the
/// environment has no transcriber, or when it is not in a composer.
///
/// In its own scope (`agentControl:prompt-mic`, in an agent command scope),
/// the button adds its commands there and is the button of one of them, so
/// a press, Space and the palette run the same command (cards ^y9b0k3f and
/// ^hntajd7): Start Dictation / Stop Dictation (`agent.toggleDictation`), or
/// Open Privacy Settings… (`agent.openPrivacySettings`) while the person
/// denied the permission. Out of an agent command scope, a press runs the
/// same actions. A session that fails shows its error to the person in an
/// alert, and the log keeps it too.
public struct SpeechInputButton: View {
  /// The state of the button.
  enum Phase: Equatable {
    /// No session runs.
    case idle
    /// A session runs. `level` is the last input level of the microphone,
    /// from `0` (silence) to `1` (loud), or `nil` until the transcriber sends
    /// the first one.
    case recording(level: Double?)
    /// The user did not give permission.
    case denied
  }

  /// The accessibility identifier of the button.
  public static let identifier = "prompt-mic"

  @Environment(\.speechTranscriber) private var transcriber
  @Environment(\.promptText) private var text

  @State private var phase = Phase.idle
  @State private var session: Task<Void, Never>?

  /// The text of the error of the last session that failed, while the alert
  /// shows it, or `nil`.
  @State private var failure: String?

  /// Opens the privacy settings for Open Privacy Settings….
  @Environment(\.openURL) private var openURL

  @Environment(\.speechInputPhaseReport) private var reportPhase

  /// The log of the button.
  private static let logger = Logger(subsystem: "AgentViewKit", category: "SpeechInputButton")

  /// Makes the button.
  public init() {}

  /// The composer text with a transcript after the start text.
  ///
  /// The function puts one space between the start text and the transcript,
  /// unless the start text is empty or ends with white space. The start text
  /// keeps its attributes, such as the `link` of a file chip.
  ///
  /// - Parameters:
  ///   - base: The composer text at the start of the session.
  ///   - transcript: The transcript of the session until now.
  /// - Returns: The new composer text.
  static func transcribedText(base: AttributedString, transcript: String) -> AttributedString {
    let needsSpace = base.characters.last.map { !$0.isWhitespace } ?? false
    return base + AttributedString((needsSpace ? " " : "") + transcript)
  }

  public var body: some View {
    if let transcriber, let text {
      OwnScopeCommandView(segment: AgentScopeKind.control(Self.identifier)) {
        [
          .toggleDictation(isRecording: { isRecording }, isAvailable: { phase != .denied }) {
            toggle(transcriber: transcriber, text: text)
          },
          .openPrivacySettings(isAvailable: { phase == .denied }) { openPrivacySettings(at: $0) },
        ]
      } bound: {
        EditorButton(command: phase == .denied ? .openPrivacySettings : .toggleDictation, variableValue: level, look: .action)
      } unbound: {
        EditorButton(title, systemImage: symbol, variableValue: level, look: .action) {
          press(transcriber: transcriber, text: text)
        }
      }
      .accessibilityValue(Self.valueText(of: phase))
      .circleAction(identifier: Self.identifier)
      .onDisappear { stop(transcriber: transcriber) }
      .alert(
        String(localized: "Dictation Failed", bundle: .module), isPresented: isShowingFailure,
        presenting: failure
      ) { _ in
        EditorDialogAction(String(localized: "OK", bundle: .module)) { failure = nil }
      } message: { failure in
        Text(failure)
      }
    }
  }

  /// Whether the alert of a failed session shows.
  private var isShowingFailure: Binding<Bool> {
    Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
  }

  /// Whether a session runs.
  private var isRecording: Bool {
    if case .recording = phase { true } else { false }
  }

  /// The action of a press out of an agent command scope: the action of the
  /// command of the phase.
  ///
  /// - Parameters:
  ///   - transcriber: The transcriber of the session.
  ///   - text: The composer text.
  private func press(transcriber: any SpeechTranscriber, text: Binding<AttributedString>) {
    guard phase != .denied else {
      openPrivacySettings(at: DictationCommands.speechRecognitionSettings)
      return
    }
    toggle(transcriber: transcriber, text: text)
  }

  /// Opens the privacy settings, the way out of a denied permission. The
  /// button goes back to idle, so the next press asks for the permission
  /// again, after the person allowed it there.
  ///
  /// - Parameter url: The pane of the privacy settings.
  private func openPrivacySettings(at url: URL) {
    openURL(url)
    show(.idle)
  }

  /// The symbol of the button in its phase. It has no tint of its own,
  /// because only the primary action of the composer (Send) has a tint.
  private var symbol: String {
    switch phase {
    case .recording: AgentSymbol.listening
    case .idle: AgentSymbol.microphone
    case .denied: AgentSymbol.microphoneUnavailable
    }
  }

  /// The input level that fills the symbol: the last level of a session that
  /// runs, or `nil` for a plain symbol.
  private var level: Double? {
    guard case .recording(let level) = phase else { return nil }
    return level
  }

  /// The title of the button in its phase: its accessibility label and its
  /// tooltip, because the button shows its symbol alone.
  private var title: String {
    switch phase {
    case .recording: DictationCommands.stopTitle
    case .idle: DictationCommands.startTitle
    case .denied: DictationCommands.openPrivacySettingsTitle
    }
  }

  /// The accessibility value of the button in `phase`.
  ///
  /// - Parameter phase: The phase of the button.
  /// - Returns: "Recording", with the input level as a whole percentage once
  ///   the transcriber sent one, or the text of a phase with no session.
  static func valueText(of phase: Phase) -> String {
    switch phase {
    case .recording(level: nil): String(localized: "Recording", bundle: .module)
    case .recording(level: let level?):
      String(
        localized: "Recording, input level \(level.formatted(.percent.precision(.fractionLength(0))))",
        bundle: .module)
    case .idle: String(localized: "Not recording", bundle: .module)
    case .denied: String(localized: "Not allowed", bundle: .module)
    }
  }

  /// Starts a session, or stops the session that runs.
  ///
  /// - Parameters:
  ///   - transcriber: The transcriber of the session.
  ///   - text: The composer text.
  private func toggle(transcriber: any SpeechTranscriber, text: Binding<AttributedString>) {
    if case .recording = phase {
      stop(transcriber: transcriber)
      return
    }
    show(.recording(level: nil))
    session = Task { @MainActor in
      await record(transcriber: transcriber, text: text)
    }
  }

  /// Stops the session that runs. The composer text does not change.
  ///
  /// - Parameter transcriber: The transcriber of the session.
  private func stop(transcriber: any SpeechTranscriber) {
    guard case .recording = phase else { return }
    session?.cancel()
    session = nil
    transcriber.stop()
    show(.idle)
  }

  /// Asks for permission, then writes each transcript into the composer text
  /// until the session ends.
  ///
  /// - Parameters:
  ///   - transcriber: The transcriber of the session.
  ///   - text: The composer text.
  private func record(transcriber: any SpeechTranscriber, text: Binding<AttributedString>) async {
    guard await transcriber.requestAuthorization() else {
      show(.denied)
      return
    }
    guard !Task.isCancelled else { return }
    let base = text.wrappedValue
    do {
      for try await event in try transcriber.start() {
        switch event {
        case .transcript(let transcript):
          text.wrappedValue = Self.transcribedText(base: base, transcript: transcript)
        case .level(let level):
          show(.recording(level: level))
        }
      }
    } catch {
      Self.logger.error("Dictation failed: \(error.localizedDescription, privacy: .public)")
      failure = error.localizedDescription
    }
    guard !Task.isCancelled else { return }
    show(.idle)
    session = nil
  }

  /// Sets the phase of the button, and reports it through
  /// ``SwiftUI/EnvironmentValues/speechInputPhaseReport``.
  ///
  /// - Parameter newPhase: The new phase.
  private func show(_ newPhase: Phase) {
    phase = newPhase
    reportPhase?(newPhase)
  }
}

extension EnvironmentValues {
  /// The ``ObservationReport`` that gets each phase of the nearest
  /// ``SpeechInputButton``, or `nil`.
  ///
  /// The button calls the report in the same step as the change of its phase.
  /// Each new input level of a session is a change of its phase.
  @Entry var speechInputPhaseReport: ObservationReport<SpeechInputButton.Phase>? = nil
}

#Preview("Microphone") {
  @Previewable @State var text = AttributedString()
  SpeechInputButton()
    .environment(\.speechTranscriber, SystemSpeechTranscriber())
    .environment(\.promptText, $text)
}
