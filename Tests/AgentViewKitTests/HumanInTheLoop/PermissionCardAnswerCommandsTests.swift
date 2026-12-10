@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import EditorStyle
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// Tests of the answer commands that a permission card registers at its own
/// scope (``PermissionCommandsMount``), each run with no key and no button.
///
/// A card that shows must stay answerable, so the card registers the answer
/// commands whatever command groups the host turns off. The beds of these
/// tests register no verb at the scope of the thread, as a host that turns off
/// `control` does.
@MainActor struct PermissionCardAnswerCommandsTests {
  /// The kind of an option that no ACP option has.
  static let folderKind = PermissionOptionKind.unknown("folder")

  /// The kinds of the options of the request of each test.
  static let kinds: [PermissionOptionKind] = [.allowOnce, .allowAlways, .rejectOnce, .rejectAlways, folderKind]

  /// One card in a command system with no verb at the scope of the thread:
  /// the scope of the card with its mount, and the scope of each option
  /// button.
  final class Bed {
    /// The command system.
    let system = CommandSystem()

    /// The mount of the card.
    let mount = PermissionCommandsMount(place: .card)

    /// The path of the scope of the card.
    let cardPath: FocusPath

    /// The pending request of the card.
    let request: PendingPermissionRequest

    /// Makes the bed and attaches the mount with the answers out of the
    /// menus, as while the host turns off `control`.
    ///
    /// - Parameters:
    ///   - session: The scripted session.
    ///   - starts: The report that gets the method of each request that a
    ///     command starts.
    init(session: ScriptedSession, starts: ObservationReport<String>) async throws {
      request = try await session.receivePermissionRequest(
        id: AgentCommandFixtures.agentRequestID,
        params: PermissionAnswerCommandsTests.makeParams(kinds: PermissionCardAnswerCommandsTests.kinds))
      let thread = FocusPath.root(AgentCommandTarget.segment(for: session.model))
      let card = AgentScopeKind.request(request.id)
      cardPath = thread.appending(card)
      let request = request
      var registry = CommandRegistry()
      registry.tree = registry.tree.merging(nil, by: .scope, at: thread)
      registry.tree = registry.tree.merging({ $0.contributeSubject(card, request) }, by: .scope, at: cardPath)
      for option in request.request.options {
        let choice = PermissionOptionChoice(option)
        registry.tree = registry.tree.merging(
          { $0.permissionOption = choice }, by: .scope, at: optionPath(option.optionId))
      }
      system.registry = registry
      var blocks = PermissionCommandBlocks()
      blocks.session = session.model
      blocks.requestStartReport = starts
      blocks.answersInMenus = false
      blocks.isPending = { [model = session.model, id = request.id] in
        model.pendingPermissions.contains { $0.id == id }
      }
      mount.update(blocks)
      mount.attach(to: system, at: cardPath)
    }

    /// The path of the scope of the button of an option.
    ///
    /// - Parameter id: The id of the option.
    /// - Returns: The path.
    func optionPath(_ id: PermissionOptionId) -> FocusPath {
      cardPath.appending(AgentScopeKind.permissionOption(id))
    }
  }

  /// A production change that fails this test: the card does not register
  /// the answer commands at its own scope, so a host that turns off
  /// `control` leaves a request that no button can answer.
  @Test(arguments: [AgentCommandVerb.approvePending, .approveAlways, .rejectPending, .rejectAlways])
  func withControlOffEachAnswerOfTheCardAnswers(verb: AgentCommandVerb) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let bed = try await Bed(session: session, starts: starts.report)
    defer { bed.mount.detach() }

    try #require(bed.system.registry.perform(verb.id, at: bed.cardPath))
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == verb.permissionKind?.wireValue)
  }

  /// A production change that fails this test: with `control` off, the
  /// answer commands of the card keep their places in the menus.
  @Test func withControlOffTheAnswersOfTheCardHaveNoPlaceInAMenu() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let bed = try await Bed(session: session, starts: ReportRecorder<String>().report)
    defer { bed.mount.detach() }

    for verb in PermissionCommandsMount.answerVerbs {
      let definition = try #require(bed.system.registry.definition(for: verb.id, at: bed.cardPath), "\(verb)")
      #expect(definition.menu == nil, "\(verb)")
      #expect(definition.contextMenu == nil, "\(verb)")
    }
  }

  /// A production change that fails this test: the button of an option of
  /// an unknown kind runs Approve Request, so it shows the Approve symbol, or
  /// Select Answer selects another option.
  @Test func selectAnswerSelectsTheUnknownOptionOfItsButton() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let bed = try await Bed(session: session, starts: starts.report)
    defer { bed.mount.detach() }
    let folder = try #require(bed.request.request.options.first { $0.kind == Self.folderKind })

    try #require(bed.system.registry.perform(.selectPermissionOption, at: bed.optionPath(folder.optionId)))
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == Self.folderKind.wireValue)
  }

  /// A production change that fails this test: an option of an unknown kind
  /// gets the Approve symbol.
  @Test func selectAnswerHasANeutralSymbol() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let bed = try await Bed(session: session, starts: ReportRecorder<String>().report)
    defer { bed.mount.detach() }

    let definition = try #require(bed.system.registry.definition(for: .selectPermissionOption, at: bed.cardPath))

    #expect(definition.icon == ItemStatus.unknown.systemImage)
    #expect(definition.icon != AgentSymbol.accept)
  }

  /// A production change that fails this test: Select Answer runs out of
  /// the scope of a button of an unknown kind.
  @Test func selectAnswerIsNotAvailableAtTheCard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let bed = try await Bed(session: session, starts: ReportRecorder<String>().report)
    defer { bed.mount.detach() }

    #expect(!bed.system.registry.perform(.selectPermissionOption, at: bed.cardPath))
  }
}
