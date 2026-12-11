@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import Foundation
import FoundationModelsACPClient
import Testing

/// Tests for the attachment verbs as EditorKit commands, with no window
/// (AVK-11, D108).
///
/// Each test registers the commands with ``AgentAttachmentRegistration``, as
/// the mount of an attachment scope does, in a registry with no window. The
/// scope node at the path of the attachment gives the attachment as its
/// subject, as `.commandScope(segment:subject:)` does. A run goes to a
/// ``RecordingAttachmentFileService``, so no system service opens. A run of
/// Inspect goes to the inspect action of the target, which the fixture
/// records.
@MainActor struct AgentAttachmentCommandsTests {
  /// The raw session id of the thread scope of the tests.
  static let sessionID = "attachment-thread"

  /// The row key of the message scope of the tests.
  static let messageRowKey = "message-1"

  /// The URL of an attachment that is not a local file.
  static let webURL = URL(string: "https://example.com/report.pdf")

  /// The objects of one registration test.
  struct Fixture {
    /// The target of the scope.
    let target: AgentAttachmentTarget
    /// The service that records each run.
    let service: RecordingAttachmentFileService
    /// The registry with the scope.
    var registry: CommandRegistry
    /// The path of the attachment scope.
    let path: FocusPath
    /// The files of each run of Inspect, in order.
    let inspected: InspectLog
  }

  /// The files of each run of Inspect.
  final class InspectLog {
    /// The files of each run, in order.
    var runs: [[AgentViewKit.Attachment]] = []
  }

  /// The verbs that run on the service: each verb but Inspect.
  static var serviceVerbs: [AgentAttachmentVerb] {
    AgentAttachmentVerb.allCases.filter { $0 != .inspectAttachment }
  }

  /// The path of the thread scope that holds the attachment scope.
  static var threadPath: FocusPath {
    .root(FocusSegment(kind: AgentScopeKind.thread, id: sessionID))
  }

  /// Registers the attachment commands of `attachment` at a path in the scope
  /// of a message of a thread.
  ///
  /// - Parameters:
  ///   - attachment: The subject of the attachment scope.
  ///   - groupsOff: The groups that the registration does not register.
  /// - Returns: The fixture.
  static func makeFixture(
    for attachment: AgentViewKit.Attachment, groupsOff: Set<AgentCommandGroup> = []
  ) -> Fixture {
    let service = RecordingAttachmentFileService()
    let target = AgentAttachmentTarget()
    target.service = service
    let inspected = InspectLog()
    target.inspect = { inspected.runs.append($0) }
    let segment = AgentScopeKind.attachment(attachment.id)
    let path = AgentCommandsTests.itemPath(AgentScopeKind.message(rowKey: messageRowKey), inThreadAt: threadPath).appending(segment)
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging({ $0.contributeSubject(segment, attachment) }, by: .scope, at: path)
    AgentAttachmentRegistration.register(target, at: path, into: &registry, groupsOff: groupsOff)
    return Fixture(target: target, service: service, registry: registry, path: path, inspected: inspected)
  }

  // MARK: - Verbs

  @Test func eachVerbHasTheKitPrefixAndATitle() {
    CommandTestSupport.expectKitPrefix(of: AgentAttachmentVerb.allCases, id: \.id)
    for verb in AgentAttachmentVerb.allCases {
      #expect(!verb.title.isEmpty, "\(verb)")
    }
  }

  /// A production change that fails this test: Save opens a save panel and
  /// its title has no ellipsis (HIG Menus: "Append an ellipsis to a menu
  /// item’s label when the action requires more information").
  @Test func saveIsSaveWithAnEllipsis() {
    #expect(AgentAttachmentVerb.saveAttachment.title == "Save…")
  }

  /// A production change that fails this test: Share opens the share picker
  /// and its title has no ellipsis.
  @Test func shareIsShareWithAnEllipsis() {
    #expect(AgentAttachmentVerb.shareAttachment.title == "Share…")
  }

  @Test func eachVerbIsInTheAttachmentGroup() {
    for verb in AgentAttachmentVerb.allCases {
      #expect(verb.group == .attachment, "\(verb)")
    }
    #expect(AgentCommandGroup.attachment.id == "agent.attachment")
    #expect(AgentCommandGroup.attachment.attachmentVerbs == AgentAttachmentVerb.allCases)
  }

  /// The verbs are in the File menu and in the context menu, in the order of
  /// the verbs. Copy has no row in the File menu: the Copy row of the Edit
  /// menu runs it.
  @Test func eachVerbIsInTheFileMenuAndTheContextMenuInVerbOrder() {
    let verbs = AgentAttachmentVerb.allCases.filter { $0 != .copyAttachment }
    for verb in verbs {
      #expect(verb.menu?.path == .file, "\(verb)")
    }
    #expect(verbs.map { $0.menu?.order } == verbs.indices.map(Double.init))
    #expect(AgentAttachmentVerb.allCases.map(\.contextMenu.order) == AgentAttachmentVerb.allCases.indices.map(Double.init))
  }

  // MARK: - Registration

  @Test func eachVerbIsInTheDefinitionsAtTheAttachmentPath() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))

    let ids = fixture.registry.definitions(at: fixture.path).map(\.id)

    #expect(Set(ids) == Set(AttachmentFixtures.verbIDs))
    #expect(ids.count == AgentAttachmentVerb.allCases.count)
  }

  @Test func theDefinitionsCarryThePlacesAndTheIcons() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))

    for verb in AgentAttachmentVerb.allCases {
      let definition = try #require(fixture.registry.definition(for: verb.id, at: fixture.path))
      #expect(CommandTestSupport.staticText(of: definition.title) == verb.title, "\(verb)")
      #expect(definition.icon == verb.icon, "\(verb)")
      #expect(definition.menu == verb.menu, "\(verb)")
      #expect(definition.contextMenu == verb.contextMenu, "\(verb)")
    }
  }

  /// A production change that fails this test: the definition of a verb
  /// drops the short title of its button, so the button shows the full title
  /// of the menus.
  @Test func theDefinitionsCarryTheButtonTitles() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))

    for verb in AgentAttachmentVerb.allCases {
      let definition = try #require(fixture.registry.definition(for: verb.id, at: fixture.path))
      let buttonTitle = definition.buttonTitle.flatMap(CommandTestSupport.staticText(of:))
      #expect(buttonTitle == verb.buttonTitle, "\(verb)")
    }
  }

  @Test func noVerbIsAvailableAtAPathOutsideTheAttachmentScope() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))
    let messagePath = AgentCommandsTests.itemPath(AgentScopeKind.message(rowKey: Self.messageRowKey), inThreadAt: Self.threadPath)

    for path in [Self.threadPath, messagePath] {
      let eligibleIDs = Set(fixture.registry.eligible(path: path).map(\.id))
      #expect(fixture.registry.definitions(at: path).isEmpty, "\(path)")
      #expect(eligibleIDs.isDisjoint(with: AttachmentFixtures.verbIDs), "\(path)")
      for verb in AgentAttachmentVerb.allCases {
        #expect(!fixture.registry.perform(verb.id, at: path), "\(verb) at \(path)")
      }
    }
    #expect(fixture.service.calls.isEmpty)
  }

  @Test func theContextMenuOfAnAttachmentShowsEachVerb() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))

    let items = fixture.registry.contextMenuMirror(at: fixture.path)

    #expect(items.map(\.id) == AttachmentFixtures.verbIDs)
    #expect(items.allSatisfy { $0.isEnabled })
  }

  /// The thread verbs of a message, such as Copy Message, do not show in the
  /// context menu of an attachment in that message.
  @Test func theContextMenuOfAnAttachmentInAThreadShowsNoMessageVerb() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    var fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    let threadTarget = AgentCommandTarget()
    threadTarget.session = session
    AgentCommandRegistration.register(threadTarget, at: Self.threadPath, into: &fixture.registry)

    let ids = fixture.registry.contextMenuMirror(at: fixture.path).map(\.id)

    #expect(ids == AttachmentFixtures.verbIDs)
  }

  @Test func aGroupThatIsOffRegistersNoAttachmentVerb() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(
      for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory), groupsOff: [.attachment])

    #expect(fixture.registry.definitions(at: fixture.path).isEmpty)
    #expect(fixture.registry.contextMenuMirror(at: fixture.path).isEmpty)
  }

  @Test func theDeregistrationRemovesEachVerb() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    var fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))

    AgentAttachmentRegistration.deregister(at: fixture.path, from: &fixture.registry)

    #expect(fixture.registry.definitions(at: fixture.path).isEmpty)
    #expect(!fixture.registry.perform(AgentAttachmentVerb.openAttachment.id, at: fixture.path))
  }

  // MARK: - Runs

  @Test func aRunOfEachServiceVerbGivesTheAttachmentOfTheScopeToTheService() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let attachment = try AttachmentFixtures.attachment(named: "blob.bin", in: directory)
    let fixture = Self.makeFixture(for: attachment)

    for verb in Self.serviceVerbs {
      #expect(fixture.registry.perform(verb.id, at: fixture.path, clicked: fixture.path), "\(verb)")
    }

    #expect(
      fixture.service.calls
        == Self.serviceVerbs.map { RecordingAttachmentFileService.Call(verb: $0, attachment: attachment) })
    #expect(fixture.inspected.runs.isEmpty)
  }

  /// A production change that fails this test: Edit > Copy at an attachment
  /// copies the thread, or the message of the attachment, and not the file
  /// (HIG The menu bar: Copy "Duplicates the selected data"; card ^twkd2yt).
  @Test func theCopyRoleAtAnAttachmentCopiesTheFile() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let attachment = try AttachmentFixtures.attachment(named: "blob.bin", in: directory)
    let fixture = Self.makeFixture(for: attachment)

    _ = fixture.registry.resolveRole(.copy, from: fixture.path)

    #expect(fixture.service.calls == [RecordingAttachmentFileService.Call(verb: .copyAttachment, attachment: attachment)])
  }

  /// A production change that fails this test: the Copy of an attachment
  /// has a row in the File menu, beside the Copy of the Edit menu that runs
  /// it.
  @Test func copyHasNoRowInTheMainMenu() {
    #expect(AgentAttachmentVerb.copyAttachment.menu == nil)
  }

  /// Inspect writes the file to the inspector selection (D191): it opens no
  /// Quick Look panel and calls no service.
  @Test func aRunOfInspectGivesTheAttachmentOfTheScopeToTheInspector() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let attachment = try AttachmentFixtures.attachment(named: "blob.bin", in: directory)
    let fixture = Self.makeFixture(for: attachment)

    #expect(fixture.registry.perform(AgentAttachmentVerb.inspectAttachment.id, at: fixture.path, clicked: fixture.path))

    #expect(fixture.inspected.runs == [[attachment]])
    #expect(fixture.service.calls.isEmpty)
  }

  @Test func inspectIsNotAvailableWithNoInspector() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))
    fixture.target.inspect = nil

    let enabled = fixture.registry.contextMenuMirror(at: fixture.path).filter(\.isEnabled).map(\.id)

    #expect(enabled == Self.serviceVerbs.map(\.id))
    #expect(!fixture.registry.perform(AgentAttachmentVerb.inspectAttachment.id, at: fixture.path))
    #expect(fixture.inspected.runs.isEmpty)
  }

  // MARK: - Availability

  /// Reveal in Finder, Save and Inspect need a local file. Open and Share
  /// also work on a web URL.
  @Test func onlyOpenShareAndCopyAreAvailableForAURLThatIsNotAFile() throws {
    let url = try #require(Self.webURL)
    let fixture = Self.makeFixture(for: AgentViewKit.Attachment(url: url))

    let enabled = fixture.registry.contextMenuMirror(at: fixture.path).filter(\.isEnabled).map(\.id)

    #expect(enabled == [AgentAttachmentVerb.openAttachment, .shareAttachment, .copyAttachment].map(\.id))
    #expect(!fixture.registry.perform(AgentAttachmentVerb.revealAttachment.id, at: fixture.path))
    #expect(fixture.service.calls.isEmpty)
  }

  @Test func noVerbIsAvailableForAFileThatDoesNotExist() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let attachment = try AttachmentFixtures.attachment(named: "gone.bin", in: directory)
    try FileManager.default.removeItem(at: attachment.url)
    let fixture = Self.makeFixture(for: attachment)

    let items = fixture.registry.contextMenuMirror(at: fixture.path, unavailable: .disable)

    #expect(items.map(\.id) == AttachmentFixtures.verbIDs)
    #expect(!items.contains { $0.isEnabled })
  }

  @Test func onlyInspectIsAvailableWithNoService() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = Self.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))
    fixture.target.service = nil

    let enabled = fixture.registry.contextMenuMirror(at: fixture.path).filter(\.isEnabled).map(\.id)

    #expect(enabled == [AgentAttachmentVerb.inspectAttachment.id])
  }
}
