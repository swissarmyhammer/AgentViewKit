#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import EditorCommands
  import EditorCommandsUI
  import EditorSwiftUI
  import EditorTestSupport
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// A ``StatusBar`` with a button and a Dismiss button, in the kit style
  /// (``AgentStatusBarActionStyle``): each button is in a focus scope of its
  /// own, `agentControl:<identifier>`, so each is a target of the EditorKit
  /// jump, and a jump to each runs its own closure.
  @Suite(.serialized, .hostedSerially) @MainActor struct StatusBarTwoActionScopeHostedTests {
    /// The size of the window of the tests.
    static let windowSize = CGSize(width: 520, height: 240)

    /// The identifier of the button of the bar.
    static let actionIdentifier = "two-action-reload"

    /// The identifier of the Dismiss button of the bar.
    static let dismissIdentifier = "two-action-dismiss"

    /// The record of the presses of the buttons of the bar.
    @MainActor final class Presses {
      /// The identifier of each pressed button, in the order of the presses.
      var identifiers: [String] = []
    }

    /// A bar with a Reload button and a Dismiss button in the kit style, in
    /// the agent command scope of a session, in a window with a command
    /// system.
    struct Host: View {
      /// The session model of the command scope.
      let session: SessionModel

      /// The command system of the window.
      let system: CommandSystem

      /// The record that each press of a button adds to.
      let presses: Presses

      var body: some View {
        VStack {
          StatusBar(
            message: StatusBar.Message(
              title: "The rules cannot run", explanation: "No model is set for the rule checks.",
              symbolName: EditorSymbol.severity(.error).systemImage, identifier: "two-action-text",
              severity: .failure),
            action: StatusBar.Action(
              title: "Reload", systemImage: EditorSymbol.action(.reload).systemImage,
              identifier: StatusBarTwoActionScopeHostedTests.actionIdentifier, isEnabled: true
            ) { presses.identifiers.append(StatusBarTwoActionScopeHostedTests.actionIdentifier) },
            dismiss: .makeDismiss(identifier: StatusBarTwoActionScopeHostedTests.dismissIdentifier) {
              presses.identifiers.append(StatusBarTwoActionScopeHostedTests.dismissIdentifier)
            })
          Spacer()
        }
        .statusBarActionStyle(AgentStatusBarActionStyle())
        .agentCommandScope(session: session)
        .commandSystem(system)
        .environment(\.appearsActive, true)
        .transaction { $0.disablesAnimations = true }
      }
    }

    /// The path of the scope of the button with `identifier`.
    ///
    /// - Parameters:
    ///   - identifier: The identifier of the button.
    ///   - session: The session model of the command scope.
    /// - Returns: The path `agentControl:<identifier>` in the scope of the session.
    static func path(of identifier: String, in session: SessionModel) -> FocusPath {
      AgentCommandScopeHostedTests.path(of: session).appending(AgentScopeKind.control(identifier))
    }

    /// Shows the bar.
    ///
    /// - Parameters:
    ///   - session: The session model of the command scope.
    ///   - system: The command system of the window.
    ///   - presses: The record that each press of a button adds to.
    /// - Returns: The harness, after one render pass. The caller closes it.
    static func mount(
      session: SessionModel, system: CommandSystem, presses: Presses
    ) -> HostedViewHarness<Host> {
      let harness = HostedViewHarness(Host(session: session, system: system, presses: presses), size: windowSize)
      harness.render()
      return harness
    }

    /// Opens a jump session in the layer of the scope of the session.
    ///
    /// - Parameters:
    ///   - session: The session model of the command scope.
    ///   - system: The command system of the window.
    /// - Returns: The controller of the open session.
    /// - Throws: An issue when no session opens.
    static func openJump(in session: SessionModel, system: CommandSystem) throws -> JumpModeController {
      let jump = JumpModeController(system: system)
      try #require(jump.activate(layer: AgentCommandScopeHostedTests.path(of: session)))
      return jump
    }

    /// A production change that fails this test: the two buttons share one
    /// scope, or the Dismiss button takes no scope, so a jump shows one
    /// label for the two buttons.
    @Test func aJumpShowsALabelOnEachButtonOfTheBar() throws {
      let session = SessionModel.preview(transcript: [])
      let system = CommandSystem()
      let harness = Self.mount(session: session, system: system, presses: Presses())
      defer { harness.close() }
      let jump = try Self.openJump(in: session, system: system)

      let chips = try #require(jump.overlayState?.chips).map(\.id)

      #expect(chips.contains(Self.path(of: Self.actionIdentifier, in: session)), "\(chips)")
      #expect(chips.contains(Self.path(of: Self.dismissIdentifier, in: session)), "\(chips)")
    }

    /// A production change that fails this test: the scope of one button
    /// runs the closure of the other button.
    @Test func aJumpToEachButtonRunsItsOwnClosure() throws {
      let session = SessionModel.preview(transcript: [])
      let system = CommandSystem()
      let presses = Presses()
      let harness = Self.mount(session: session, system: system, presses: presses)
      defer { harness.close() }

      try #require(try Self.openJump(in: session, system: system).commit(Self.path(of: Self.actionIdentifier, in: session)))
      harness.render()
      #expect(presses.identifiers == [Self.actionIdentifier])

      try #require(try Self.openJump(in: session, system: system).commit(Self.path(of: Self.dismissIdentifier, in: session)))
      harness.render()
      #expect(presses.identifiers == [Self.actionIdentifier, Self.dismissIdentifier])
    }
  }
#endif
