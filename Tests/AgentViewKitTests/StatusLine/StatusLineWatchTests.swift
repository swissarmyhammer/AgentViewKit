@testable import AgentViewKit
import CoreServices
import Darwin
import FolderWatch
import FolderWatchTestSupport
import Foundation
import Observation
import SwiftUI
import Synchronization
import Testing

/// The watch of the folder of the status line through FolderWatch (D194
/// (j)). Each test gives the FSEvents events itself (``GivenFolderEvents``)
/// and ends no pause of the markers (``GivenClock``), so no test waits for an
/// event of fseventsd or for a time. A test waits for a change of the model
/// with `Observations`, which has no time limit and does not poll. A test
/// that waits at a `TestGate` has a time limit as the second end of
/// `TestGate.waitForArrival()`: the limit cancels the wait, and the gate then
/// records an issue, so the test fails and does not hang.
@MainActor @Suite struct StatusLineWatchTests {
  /// A probe whose answers the test changes, and that counts the reads of
  /// the git state and of the files.
  nonisolated final class RecordingProbe: StatusLineGitProbing {
    struct State: Sendable {
      var snapshot: StatusLineGitSnapshot?
      var reads = 0
      var fileReads = 0
    }

    let state: Mutex<State>

    init(snapshot: StatusLineGitSnapshot?) {
      state = Mutex(State(snapshot: snapshot))
    }

    /// A probe of a repository whose root is a folder.
    convenience init(repository folder: TemporaryFolder) {
      self.init(snapshot: StatusLineGitSnapshot(root: folder.path, branch: "main"))
    }

    func set(branch: String) {
      state.withLock { $0.snapshot?.branch = branch }
    }

    var reads: Int { state.withLock { $0.reads } }

    var fileReads: Int { state.withLock { $0.fileReads } }

    func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? {
      state.withLock { state in
        state.reads += 1
        return state.snapshot
      }
    }

    func files(in folder: String) async -> [String]? {
      state.withLock { $0.fileReads += 1 }
      return []
    }
  }

  /// An empty folder in the temporary folder of the user, removed at the
  /// end of the test.
  final class TemporaryFolder {
    /// The folder, as FSEvents gives its path (`/private/var/…`).
    let path: String

    init() throws {
      let url = FileManager.default.temporaryDirectory.appending(
        path: "StatusLineWatchTests-\(UUID().uuidString)", directoryHint: .isDirectory)
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
      path = FolderWatcher.eventPath(of: url)
    }

    var url: URL { URL(filePath: path, directoryHint: .isDirectory) }

    /// Makes folders below this folder.
    ///
    /// - Parameter names: The paths of the folders, relative to this folder.
    /// - Returns: The paths of the folders.
    @discardableResult
    func makeFolders(_ names: String...) throws -> [String] {
      try names.map { name in
        let folder = path + "/" + name
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        return folder
      }
    }

    /// Makes the folder a git repository with one commit.
    func makeRepository() throws {
      try StatusLineWatchTests.git(["init", "-q", "-b", "main"], in: path)
      try StatusLineWatchTests.git(["commit", "-q", "--allow-empty", "-m", "first"], in: path)
    }

    deinit {
      try? FileManager.default.removeItem(atPath: path)
    }
  }

  /// Makes a watcher with given events and a clock that the test ends.
  static func makeWatcher(_ events: any FolderEventService, clock: GivenClock = GivenClock()) -> FolderWatcher {
    FolderWatcher(events: events, clock: clock)
  }

  /// Makes a model with a probe and a watcher. By default it has no pause
  /// between two reads of changes, so no test waits for a time.
  static func makeModel(
    probe: any StatusLineGitProbing, watcher: FolderWatcher?, homeFolder: String = "/Users/nobody",
    clock: any Clock<Duration> = ContinuousClock(), pause: Duration = .zero,
    readState: @escaping @Sendable (WatchedFolder) -> FolderWatchState = { $0.state }
  ) -> StatusLineModel {
    StatusLineModel(
      probe: probe, walk: { _ in [] }, displayName: { _ in nil }, folderWatcher: watcher, homeFolder: homeFolder,
      clock: clock, pause: pause, readState: readState)
  }

  /// The watched folders of a watcher, sorted, with no `/` at the end.
  static func watchedFolders(of watcher: FolderWatcher) -> [String] {
    watcher.states.keys.map { String($0.path(percentEncoded: false).dropLast()) }.sorted()
  }

  /// Waits until a condition on the model is true. Each change of a value
  /// that the condition reads checks it again.
  static func wait(
    for model: StatusLineModel, until condition: @escaping @MainActor @Sendable (StatusLineModel) -> Bool
  ) async {
    for await isTrue in Observations({ condition(model) }) where isTrue {
      return
    }
  }

  // MARK: - What the line watches

  @Test func aFolderInNoRepositoryStartsNoWatch() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let probe = RecordingProbe(snapshot: nil)
    let model = Self.makeModel(probe: probe, watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    #expect(events.startedPaths.isEmpty)
    #expect(watcher.states.isEmpty)
    #expect(model.watchState == .off)
    #expect(model.files == [])
    // The read that the view asks for, such as at the end of a turn.
    await model.refresh()
    #expect(probe.fileReads == 2)
    #expect(events.startedPaths.isEmpty)
  }

  @Test func aFolderBelowTheRootWatchesTheRoot() async throws {
    let root = try TemporaryFolder()
    let sources = try root.makeFolders(".git", "Sources")[1]
    let watcher = Self.makeWatcher(GivenFolderEvents())
    let model = Self.makeModel(probe: RecordingProbe(repository: root), watcher: watcher)

    await model.follow(sources, ignoreSubmodules: false)

    #expect(Self.watchedFolders(of: watcher) == [root.path])
  }

  @Test func aRepositoryRootedInTheHomeFolderWatchesOnlyItsGitFolder() async throws {
    let home = try TemporaryFolder()
    let folders = try home.makeFolders(".git", "Documents")
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let model = Self.makeModel(probe: RecordingProbe(repository: home), watcher: watcher, homeFolder: home.path)

    await model.follow(folders[1], ignoreSubmodules: false)

    #expect(Self.watchedFolders(of: watcher) == [folders[0]])
    #expect(!events.startedPaths.joined().contains { $0 == home.path || $0 == home.path + "/" })
  }

  @Test func noRepositoryGivesAWatchOfTheRootFolderOrOfTheHomeFolder() {
    let home = "/Users/nobody"
    func paths(_ root: String, gitFolder: String? = nil) -> [String] {
      StatusLineFolderWatches.paths(
        of: StatusLineGitSnapshot(root: root, gitFolder: gitFolder), homeFolder: home)
    }
    #expect(paths("/") == ["/.git"])
    #expect(paths(home) == [home + "/.git"])
    #expect(paths("/Users") == ["/Users/.git"])
    #expect(paths(home + "/code") == [home + "/code"])
    #expect(paths(home + "/code", gitFolder: home + "/code/.git") == [home + "/code"])
    // A linked work tree and a submodule keep their git folder elsewhere.
    #expect(paths("/work", gitFolder: "/main/.git") == ["/work", "/main/.git"])
    // A git folder that is the home folder itself is not watched.
    #expect(paths("/work", gitFolder: home) == ["/work"])
  }

  @Test func aLinkedWorkTreeWatchesTheGitFolderOfItsRepository() async throws {
    let main = try TemporaryFolder()
    let other = try TemporaryFolder()
    try main.makeRepository()
    let tree = other.path + "/tree"
    try Self.git(["worktree", "add", "-q", "-b", "side", tree], in: main.path)

    let snapshot = await LibGit2StatusLineProbe().snapshot(of: tree, ignoreSubmodules: false)

    let repository = try #require(snapshot)
    #expect(StatusLineFolderWatches.paths(of: repository, homeFolder: "/Users/nobody") == [tree, main.path + "/.git"])
  }

  @Test func theProofOfTheWatchReadsTheGitStateAgain() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let probe = RecordingProbe(repository: folder)
    let model = Self.makeModel(probe: probe, watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(model.watchState == .notWatched(markerError: nil))
    // A change that FSEvents does not give: the stream is not proved yet.
    probe.set(branch: "feature")
    _ = await events.nextMarker()

    events.give(markerOf: folder.url)

    await Self.wait(for: model) { $0.git?.branch == "feature" && $0.watchState == .live }
    // A change reads what the line shows live, not the files.
    #expect(probe.fileReads == 1)
  }

  // MARK: - A busy writer

  @Test func aBusyWriterCausesOneReadInEachInterval() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let probe = RecordingProbe(repository: folder)
    let clock = GivenClock()
    let model = Self.makeModel(
      probe: probe, watcher: Self.makeWatcher(events), clock: clock, pause: StatusLineModel.refreshInterval)
    await model.follow(folder.path, ignoreSubmodules: false)
    let before = probe.reads

    for index in 0..<50 {
      events.give(changeAt: URL(filePath: folder.path + "/file\(index)"))
    }

    // The clock does not end the pause, so no second read can come.
    #expect(await clock.waitForNextSleep() == .seconds(1))
    #expect(probe.reads - before == 1)
  }

  @Test func theLastChangeOfABusyWriterIsRead() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let probe = RecordingProbe(repository: folder)
    let clock = GivenClock()
    let model = Self.makeModel(
      probe: probe, watcher: Self.makeWatcher(events), clock: clock, pause: StatusLineModel.refreshInterval)
    await model.follow(folder.path, ignoreSubmodules: false)
    let before = probe.reads
    probe.set(branch: "first")
    events.give(changeAt: URL(filePath: folder.path + "/first"))
    await Self.wait(for: model) { $0.git?.branch == "first" }
    probe.set(branch: "last")
    events.give(changeAt: URL(filePath: folder.path + "/last"))

    await clock.endNextSleep()

    await Self.wait(for: model) { $0.git?.branch == "last" }
    #expect(probe.reads - before == 2)
  }

  // MARK: - The main actor

  @Test func theStateOfAWatchIsReadOffTheMainActor() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let onMain = Mutex<[Bool]>([])
    let model = Self.makeModel(
      probe: RecordingProbe(repository: folder), watcher: Self.makeWatcher(events),
      readState: { watched in
        onMain.withLock { $0.append(pthread_main_np() != 0) }
        return watched.state
      })
    await model.follow(folder.path, ignoreSubmodules: false)

    events.give(markerOf: folder.url)

    await Self.wait(for: model) { $0.watchState == .live }
    let reads = onMain.withLock { $0 }
    #expect(!reads.isEmpty)
    #expect(!reads.contains(true))
  }

  @Test func aStreamThatCannotStartReachesTheViewAsAState() async throws {
    let folder = try TemporaryFolder()
    let events = QuietFolderEvents(refusingStarts: true)
    let watcher = Self.makeWatcher(events)
    let snapshot = StatusLineGitSnapshot(root: folder.path, branch: "main")
    let model = Self.makeModel(probe: RecordingProbe(snapshot: snapshot), watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    // The state gives the cause of the failure: the path that FSEvents
    // could not watch.
    if case .failed(.streamNotStarted(let path)) = model.watchState {
      #expect(path.hasPrefix(folder.path))
    } else {
      Issue.record("state \(model.watchState)")
    }
    #expect(model.git == snapshot)
    let starts = events.startCount
    await model.refresh()
    #expect(events.startCount > starts)
  }

  /// A fake FSEvents service whose rule for each start of a stream comes
  /// from the folders that the stream watches. A start that FSEvents
  /// refuses is the same as FSEvents that has too many streams. An accepted
  /// start gives a stream of ``QuietFolderEvents``, from the start that the
  /// watcher asks for; that stream gives no events. The service keeps only
  /// the entry of a gate, so a test that lets go of the gate with no release
  /// gets an issue, and the held start gives no stream.
  nonisolated final class RuledStartEvents: FolderEventService {
    /// The rule for a start of a stream.
    enum StartRule: Sendable {
      /// FSEvents cannot start the stream.
      case refuse
      /// The start records its arrival at the gate of the entry, and waits
      /// for the release of the gate.
      case hold(TestGate.Entry)
      /// The start gives a stream.
      case accept
    }

    let quiet = QuietFolderEvents()
    /// The rule for each folder. A start of a stream that watches no folder
    /// of the rules is accepted.
    let rules: Mutex<[String: StartRule]>

    /// Makes the service.
    ///
    /// - Parameter rules: The rule for each folder.
    init(rules: [String: StartRule]) {
      self.rules = Mutex(rules)
    }

    /// Sets the rule for each later start of a stream that watches a folder.
    ///
    /// - Parameters:
    ///   - rule: The rule.
    ///   - folder: The folder.
    func setRule(_ rule: StartRule, for folder: String) {
      rules.withLock { $0[folder] = rule }
    }

    /// The rules for a start of a stream that watches some paths: the rule
    /// of each folder that contains a path.
    ///
    /// - Parameter paths: The paths of the stream.
    /// - Returns: The rules.
    func startRules(watching paths: [String]) -> [StartRule] {
      rules.withLock { rules in
        rules.filter { folder, _ in paths.contains { $0.hasPrefix(folder) } }.map(\.value)
      }
    }

    func currentEventID() -> FSEventStreamEventId {
      quiet.currentEventID()
    }

    /// Starts a stream. A refusal of one folder of the stream refuses the
    /// start; then each hold of a folder holds the start at its gate.
    func startStream(
      watching paths: [String], from start: FolderStreamStart, groupingLatency: Duration, on queue: DispatchQueue,
      delivering deliver: @escaping @Sendable ([FolderEvent]) -> Void
    ) -> (any FolderEventStream)? {
      let rules = startRules(watching: paths)
      guard !rules.contains(where: { if case .refuse = $0 { true } else { false } }) else { return nil }
      for case .hold(let entry) in rules {
        entry.recordArrival()
        guard entry.blockUntilReleased() else { return nil }
      }
      return quiet.startStream(
        watching: paths, from: start, groupingLatency: groupingLatency, on: queue, delivering: deliver)
    }

    func writeMarker(atFolder path: String, keeping access: FolderAccess) {}
  }

  /// A production change that fails this test: the model keeps the failure
  /// of a path after a later start of its watch, so the sign stays.
  @Test func aWatchThatStartsAfterAFailureRemovesTheSign() async throws {
    let folder = try TemporaryFolder()
    let events = RuledStartEvents(rules: [folder.path: .refuse])
    let watcher = Self.makeWatcher(events)
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    guard case .failed = model.watchState else {
      Issue.record("state \(model.watchState)")
      return
    }
    #expect(StatusLineWatchSign.sign(for: model.watchState) != nil)

    events.setRule(.accept, for: folder.path)
    await model.refresh()

    // The read starts the watch and sets the state before it returns, so
    // the test waits for no event.
    #expect(model.watchState == .notWatched(markerError: nil))
    #expect(StatusLineWatchSign.sign(for: model.watchState) == nil)
  }

  /// The SwiftUI task that follows a folder is cancelled when its key
  /// changes. A cancelled watch is no fault of the watch, so it does not
  /// hide the failure of a different path. The git folder outside the root
  /// is the second watch. A production change that fails this test: the
  /// model keeps `FolderWatchError.cancelled` as the failure of the git
  /// folder, so the state can be `.failed(.cancelled)` with no sign.
  ///
  /// The time limit is the second end of the wait at the gate. Its source is
  /// the DocC of `TestGate.waitForArrival()` in FolderWatchTestSupport: a
  /// cancel ends `waitForArrival()`, "so the time limit of the suite fails
  /// the test". The limit is five minutes, not the minute of the suites of
  /// FolderWatch: in the run of the whole suite the tests of the main actor
  /// queue for about a minute, so a limit of one minute ends a test that only
  /// waits for its turn.
  @Test(.timeLimit(.minutes(5)))
  func aCancelledWatchDoesNotHideTheFailureOfADifferentPath() async throws {
    let root = try TemporaryFolder()
    let gitFolder = try TemporaryFolder()
    let gate = TestGate()
    defer { gate.release() }
    let events = RuledStartEvents(rules: [root.path: .refuse, gitFolder.path: .hold(gate.entry)])
    let watcher = Self.makeWatcher(events)
    let snapshot = StatusLineGitSnapshot(root: root.path, branch: "main", gitFolder: gitFolder.path)
    let model = Self.makeModel(probe: RecordingProbe(snapshot: snapshot), watcher: watcher)
    let follow = Task { await model.follow(root.path, ignoreSubmodules: false) }

    // A cancel of the test (its time limit) ends this wait with an issue.
    await gate.waitForArrival()
    follow.cancel()
    // The cancel ends the wait of the held watch. The release of the gate
    // at a cancel of the test is the second end of this wait.
    await withTaskCancellationHandler {
      await follow.value
    } onCancel: {
      gate.release()
    }

    if case .failed(.streamNotStarted(let path)) = model.watchState {
      #expect(path.hasPrefix(root.path))
    } else {
      Issue.record("state \(model.watchState)")
    }
    #expect(StatusLineWatchSign.sign(for: model.watchState) != nil)
  }

  // MARK: - Marker errors through a restart of the stream

  /// Follows a folder whose markers the system refuses with `EPERM`, and
  /// waits until the line shows the error. When the call returns, the
  /// watcher recorded the result of the first marker, and the marker timer
  /// waits for a pause that the test does not end.
  ///
  /// - Parameters:
  ///   - folder: The folder.
  ///   - events: The events of the watcher of the model.
  ///   - model: The model.
  static func followRefusedFolder(
    _ folder: TemporaryFolder, events: GivenFolderEvents, model: StatusLineModel
  ) async {
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(await events.nextMarker() == FolderWatcher.eventPath(of: folder.url))
    await wait(for: model) { $0.watchState == .notWatched(markerError: EPERM) }
    #expect(StatusLineWatchSign.sign(for: model.watchState) != nil)
  }

  /// The watch of a second folder on the shared watcher, such as a folder
  /// of a different session, restarts the stream. FolderWatch keeps the
  /// marker error of a folder that is not live through the restart, and the
  /// line reads that state directly. A production change that fails this
  /// test: the line loses the error at the restart, so the sign hides and
  /// shows again, or the line keeps the error after the proof of the folder.
  @Test func aMarkerErrorStaysThroughARestartOfTheStreamUntilTheFolderIsLive() async throws {
    let folder = try TemporaryFolder()
    let other = try TemporaryFolder()
    let events = GivenFolderEvents(refusingMarkersWith: FolderMarkerFailure(code: EPERM))
    let clock = GivenClock()
    let watcher = Self.makeWatcher(events, clock: clock)
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await Self.followRefusedFolder(folder, events: events, model: model)

    let otherWatch = try await watcher.watch(other.url)

    #expect(events.startedPaths.count == 2)
    // The read sets the state of the line from the states of the watches
    // before it returns, so the test waits for no event.
    await model.refresh()
    #expect(model.watchState == .notWatched(markerError: EPERM))
    // The system refuses the first markers of the new stream too. The pause
    // after them starts when the watcher recorded their results. The cancel
    // of the old timer can end its open pause first; that pause gives no
    // duration.
    let markers = Set([await events.nextMarker(), await events.nextMarker()].compactMap { $0 })
    #expect(markers == Set([folder.url, other.url].map { FolderWatcher.eventPath(of: $0) }))
    if await clock.waitForNextSleep() == nil {
      await clock.waitForNextSleep()
    }
    await model.refresh()
    #expect(model.watchState == .notWatched(markerError: EPERM))
    #expect(StatusLineWatchSign.sign(for: model.watchState) != nil)

    events.give(markerOf: folder.url)

    await Self.wait(for: model) { $0.watchState == .live }
    #expect(StatusLineWatchSign.sign(for: model.watchState) == nil)
    await otherWatch.stop()
  }

  /// A removed folder waits for its folder with no error while the system
  /// writes the marker of the folder above it. A production change that
  /// fails this test: the line keeps the error of the removed folder, so
  /// the sign tells a wrong reason.
  @Test func aRemovedFolderLosesTheMarkerError() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents(refusingMarkersWith: FolderMarkerFailure(code: EPERM))
    let watcher = Self.makeWatcher(events)
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await Self.followRefusedFolder(folder, events: events, model: model)
    events.refuseMarkers(with: nil)

    try FileManager.default.removeItem(atPath: folder.path)
    events.give(removalOf: folder.url)

    #expect(Array(watcher.states.values) == [.waitingForFolder(nil)])
    await Self.wait(for: model) { $0.watchState == .notWatched(markerError: nil) }
    #expect(StatusLineWatchSign.sign(for: model.watchState) == nil)
  }

  /// A production change that fails this test: the line keeps the marker
  /// error of a folder that it does not watch.
  @Test func aFolderThatIsNotWatchedLosesTheMarkerError() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents(refusingMarkersWith: FolderMarkerFailure(code: EPERM))
    let watcher = Self.makeWatcher(events)
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await Self.followRefusedFolder(folder, events: events, model: model)

    await model.follow(nil, ignoreSubmodules: false)

    #expect(model.watchState == .off)
    #expect(StatusLineWatchSign.sign(for: model.watchState) == nil)
  }

  @Test func aRefusedMarkerGivesItsErrorNumber() async throws {
    let folder = try TemporaryFolder()
    let watcher = Self.makeWatcher(GivenFolderEvents(refusingMarkersWith: FolderMarkerFailure(code: EPERM)))
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    await Self.wait(for: model) { $0.watchState == .notWatched(markerError: EPERM) }
  }

  @Test func followOfNoFolderStopsTheWatch() async throws {
    let folder = try TemporaryFolder()
    let watcher = Self.makeWatcher(GivenFolderEvents())
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(watcher.states.count == 1)

    await model.follow(nil, ignoreSubmodules: false)

    #expect(watcher.states.isEmpty)
    #expect(model.watchState == .off)
  }

  @Test func theStateOfTheLineJoinsTheStatesOfTheWatches() {
    #expect(StatusLineFolderWatches.watchState(of: [], failure: nil) == .off)
    #expect(StatusLineFolderWatches.watchState(of: [.live, .live], failure: nil) == .live)
    #expect(StatusLineFolderWatches.watchState(of: [.live, .notWatched(nil)], failure: nil) == .notWatched(markerError: nil))
    let refused = FolderMarkerFailure(code: EPERM)
    #expect(StatusLineFolderWatches.watchState(of: [.notWatched(refused)], failure: nil) == .notWatched(markerError: EPERM))
    let failure = FolderWatchError.streamNotStarted(path: "/f")
    #expect(StatusLineFolderWatches.watchState(of: [.live], failure: failure) == .failed(failure))
    // A folder that does not exist yet is not live.
    #expect(
      StatusLineFolderWatches.watchState(of: [.live, .waitingForFolder(nil)], failure: nil) == .notWatched(markerError: nil))
    #expect(
      StatusLineFolderWatches.watchState(of: [.waitingForFolder(refused)], failure: nil) == .notWatched(markerError: EPERM))
    // A refused marker shows before a start that waits, in each order.
    let other = FolderMarkerFailure(code: EROFS)
    for states in [[FolderWatchState.notWatched(nil), .notWatched(refused), .notWatched(other)],
                   [.notWatched(other), .notWatched(refused), .notWatched(nil)]] {
      #expect(StatusLineFolderWatches.watchState(of: states, failure: nil) == .notWatched(markerError: min(EPERM, EROFS)))
    }
  }

  // MARK: - Findings of the review of 81676570

  /// A probe that gives its snapshots in order, and then the last one.
  nonisolated final class SequenceProbe: StatusLineGitProbing {
    let snapshots: Mutex<[StatusLineGitSnapshot]>

    init(_ snapshots: [StatusLineGitSnapshot]) {
      self.snapshots = Mutex(snapshots)
    }

    func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? {
      snapshots.withLock { $0.count > 1 ? $0.removeFirst() : $0.first }
    }

    func files(in folder: String) async -> [String]? { [] }
  }

  @Test func aWatchOfAPathThatIsAlreadyLiveReadsAgain() async throws {
    let root = try TemporaryFolder()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let main = StatusLineGitSnapshot(root: root.path, branch: "main")
    // A first model proves the root on the shared watcher.
    let first = Self.makeModel(probe: SequenceProbe([main]), watcher: watcher)
    await first.follow(root.path, ignoreSubmodules: false)
    events.give(markerOf: root.url)
    await Self.wait(for: first) { $0.watchState == .live }
    // The second model reads "main" first; the branch changes during that
    // read, and FSEvents gives the change only to the receivers that were
    // there. The watch of the second model is live at once.
    var feature = main
    feature.branch = "feature"
    let second = Self.makeModel(probe: SequenceProbe([main, feature]), watcher: watcher)

    await second.follow(root.path, ignoreSubmodules: false)

    await Self.wait(for: second) { $0.git?.branch == "feature" }
  }

  /// A live folder keeps its proof when another receiver of the shared
  /// watcher adds a different folder: the new stream gives the folder no
  /// marker and no batch (FolderWatch, "The proofs that a new stream keeps"),
  /// so the state of the line is never `notWatched` while the other folder
  /// proves its own watch. A production change that fails this test: the
  /// model drops the live state at a stream change that keeps the proof.
  @Test func aLiveFolderStaysLiveWhenAnotherReceiverAddsAFolder() async throws {
    let folder = try TemporaryFolder()
    let other = try TemporaryFolder()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    events.give(markerOf: folder.url)
    await Self.wait(for: model) { $0.watchState == .live }
    let seen = Mutex<[StatusLineWatchState]>([])
    let recorder = Task { @MainActor in
      for await state in Observations({ model.watchState }) { seen.withLock { $0.append(state) } }
    }
    defer { recorder.cancel() }

    // Another package of the host watches a different folder: a new stream.
    let otherWatch = try await watcher.watch(other.url)
    events.give(markerOf: other.url)
    for await states in watcher.stateChanges() where states[other.url] == .live { break }
    await otherWatch.stop()

    #expect(!seen.withLock { $0 }.contains(.notWatched(markerError: nil)))
  }

  /// A probe that counts its reads, and holds a read at a gate while the
  /// test arms it. The probe keeps only the entry of the gate, not the gate:
  /// the test keeps the gate and releases it.
  nonisolated final class GateProbe: StatusLineGitProbing {
    let reads = Mutex(0)
    let entry = Mutex<TestGate.Entry?>(nil)

    func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? {
      reads.withLock { $0 += 1 }
      if let entry = entry.withLock({ $0 }) {
        entry.recordArrival()
        // The wait blocks a thread until the release, so it runs on a
        // dispatch thread, not on a thread of the cooperative pool: a pool
        // that other tests keep busy would never run the test that
        // releases the gate.
        await withCheckedContinuation { continuation in
          DispatchQueue.global().async {
            entry.blockUntilReleased()
            continuation.resume()
          }
        }
      }
      return nil
    }

    func files(in folder: String) async -> [String]? { [] }
  }

  /// The requests for a read that come while a read runs give one more read
  /// after it, not one read for each request. A production change that
  /// fails this test: the model drops the requests that come during a read
  /// (one read in all), or it reads once for each request (six reads).
  ///
  /// The time limit is the second end of the wait at the gate. Its source is
  /// the DocC of `TestGate.waitForArrival()` in FolderWatchTestSupport: a
  /// cancel ends `waitForArrival()`, "so the time limit of the suite fails
  /// the test". The limit is five minutes, not the minute of the suites of
  /// FolderWatch: in the run of the whole suite the tests of the main actor
  /// queue for about a minute, so a limit of one minute ends a test that only
  /// waits for its turn.
  @Test(.timeLimit(.minutes(5)))
  func theChangesDuringASlowReadGiveOneMoreRead() async throws {
    let folder = try TemporaryFolder()
    let probe = GateProbe()
    let model = Self.makeModel(probe: probe, watcher: nil)
    await model.follow(folder.path, ignoreSubmodules: false)
    // The read of the follow ends before the test arms the gate: a read
    // still running would pass the gate unarmed, and no read would come to
    // it.
    await model.waitForReads()
    let gate = TestGate()
    defer { gate.release() }
    probe.entry.withLock { $0 = gate.entry }
    let before = probe.reads.withLock { $0 }

    model.requestRead()
    await gate.waitForArrival()
    for _ in 0..<5 {
      model.requestRead()
    }
    probe.entry.withLock { $0 = nil }
    gate.release()
    await model.waitForReads()

    #expect(probe.reads.withLock { $0 } - before == 2)
    #expect(!model.isReadPending)
  }

  @Test func aHostWatcherReplacesTheWatcherOfTheModel() async throws {
    let folder = try TemporaryFolder()
    let own = Self.makeWatcher(GivenFolderEvents())
    let host = Self.makeWatcher(GivenFolderEvents())
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: own)
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(own.states.count == 1)

    await model.use(host)

    #expect(own.states.isEmpty)
    #expect(host.states.count == 1)
    let fixed = StatusLineModel(fixedFolder: folder.path, git: nil, files: [])
    await fixed.use(host)
    #expect(fixed.folderWatcher == nil)
  }

  // MARK: - The one watcher of the host process

  /// Records the text of each warning.
  nonisolated final class RecordedWarnings: Sendable {
    let texts = Mutex<[String]>([])

    /// The warning that records here.
    var warning: StatusLineWatcherWarning {
      StatusLineWatcherWarning { text in self.texts.withLock { $0.append(text) } }
    }
  }

  /// The key of the folder task of a line that shows a folder module.
  static func follow(_ folder: String, watcher: FolderWatcher?) -> StatusLineFollow {
    StatusLineFollow(folder: folder, ignoreSubmodules: false, watcher: watcher.map(ObjectIdentifier.init))
  }

  @Test func aStatusLineWithNoWatcherInTheEnvironmentMakesNoWatcherAndWarnsOneTime() async throws {
    let folder = try TemporaryFolder()
    let recorded = RecordedWarnings()
    let warning = recorded.warning
    let first = StatusLineModel.viewModel()
    let second = StatusLineModel.viewModel()

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: nil), model: first, hostWatcher: nil, warning: warning)
    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: nil), model: second, hostWatcher: nil, warning: warning)

    #expect(first.folderWatcher == nil)
    #expect(second.folderWatcher == nil)
    #expect(first.watchState == .off)
    #expect(first.folder == folder.path)
    #expect(first.files != nil)
    let texts = recorded.texts.withLock { $0 }
    #expect(texts == [StatusLineWatcherWarning.message])
    #expect(texts.first?.contains("the host gives its FolderWatcher with .statusLineFolderWatcher(_:)") == true)
  }

  @Test func aStatusLineTakesTheWatcherOfTheEnvironmentAndDoesNotWarn() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let recorded = RecordedWarnings()
    let host = Self.makeWatcher(GivenFolderEvents())
    let model = StatusLineModel.viewModel()

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: host), model: model, hostWatcher: host, warning: recorded.warning)

    #expect(model.folderWatcher === host)
    #expect(host.states.count == 1)
    #expect(recorded.texts.withLock { $0 }.isEmpty)
  }

  @Test func aModelOfTheHostWithNoWatcherDoesNotWarn() async throws {
    let folder = try TemporaryFolder()
    let recorded = RecordedWarnings()
    let model = StatusLineModel(walk: { _ in [] }, displayName: { _ in nil }, folderWatcher: nil)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: nil), model: model, hostWatcher: nil, warning: recorded.warning)

    #expect(model.folderWatcher == nil)
    #expect(recorded.texts.withLock { $0 }.isEmpty)
  }

  @Test func aLineWithNoFolderModuleDoesNotWarn() async {
    let recorded = RecordedWarnings()
    let model = StatusLineModel.viewModel()

    await StatusLineFolderFollow.start(
      StatusLineFollow(folder: nil, ignoreSubmodules: false, watcher: nil), model: model, hostWatcher: nil,
      warning: recorded.warning)

    #expect(recorded.texts.withLock { $0 }.isEmpty)
  }

  // MARK: - The gaps of the review of 6353ad03

  @Test func theEnvironmentHasNoWatcherByDefault() {
    #expect(EnvironmentValues().statusLineFolderWatcher == nil)
  }

  /// A production change that fails this test: a view makes a model with a
  /// watcher of the kit, or a model that does not take the watcher of the
  /// environment.
  @Test func theDefaultModelsOfTheViewsHaveNoWatcherAndTakeTheWatcherOfTheEnvironment() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let host = Self.makeWatcher(GivenFolderEvents())
    for model in [StatusLineView.model(given: nil), StatusBarItems.makeModel()] {
      #expect(model.folderWatcher == nil)
      #expect(model.takesHostWatcher)

      await StatusLineFolderFollow.start(
        Self.follow(folder.path, watcher: host), model: model, hostWatcher: host, warning: RecordedWarnings().warning)

      #expect(model.folderWatcher === host)
    }
    let given = StatusLineModel(folderWatcher: nil)
    #expect(StatusLineView.model(given: given) === given)
  }

  @Test func aViewModelMovesItsWatchFromTheOldWatcherOfTheEnvironmentToTheNewOne() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let first = Self.makeWatcher(GivenFolderEvents())
    let second = Self.makeWatcher(GivenFolderEvents())
    let model = StatusLineModel.viewModel()
    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: first), model: model, hostWatcher: first, warning: RecordedWarnings().warning)
    #expect(first.states.count == 1)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: second), model: model, hostWatcher: second, warning: RecordedWarnings().warning)

    #expect(model.folderWatcher === second)
    #expect(first.states.isEmpty)
    #expect(second.states.count == 1)
  }

  /// The decision of the review: a moment with no value in the environment
  /// does not stop a live watch.
  @Test func aChangeOfTheEnvironmentToNoWatcherKeepsTheWatchAndDoesNotWarn() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let host = Self.makeWatcher(GivenFolderEvents())
    let recorded = RecordedWarnings()
    let model = StatusLineModel.viewModel()
    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: host), model: model, hostWatcher: host, warning: recorded.warning)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: nil), model: model, hostWatcher: nil, warning: recorded.warning)

    #expect(model.folderWatcher === host)
    #expect(host.states.count == 1)
    #expect(recorded.texts.withLock { $0 }.isEmpty)
  }

  @Test func aLineThatWarnedTakesAWatcherThatComesLater() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let host = Self.makeWatcher(GivenFolderEvents())
    let recorded = RecordedWarnings()
    let warning = recorded.warning
    let model = StatusLineModel.viewModel()
    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: nil), model: model, hostWatcher: nil, warning: warning)
    #expect(recorded.texts.withLock { $0 }.count == 1)
    #expect(model.watchState == .off)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: host), model: model, hostWatcher: host, warning: warning)

    #expect(model.folderWatcher === host)
    #expect(host.states.count == 1)
    #expect(model.watchState == .notWatched(markerError: nil))
    #expect(recorded.texts.withLock { $0 }.count == 1)
  }

  @Test func aModelOfTheHostMadeWithAWatcherTakesADifferentWatcherOfTheEnvironment() async throws {
    let folder = try TemporaryFolder()
    let own = Self.makeWatcher(GivenFolderEvents())
    let environment = Self.makeWatcher(GivenFolderEvents())
    let model = Self.makeModel(probe: RecordingProbe(repository: folder), watcher: own)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: environment), model: model, hostWatcher: environment,
      warning: RecordedWarnings().warning)

    #expect(model.folderWatcher === environment)
    #expect(own.states.isEmpty)
    #expect(environment.states.count == 1)
  }

  @Test func aModelOfTheHostMadeWithNoWatcherDoesNotTakeTheWatcherOfTheEnvironment() async throws {
    let folder = try TemporaryFolder()
    let environment = Self.makeWatcher(GivenFolderEvents())
    let model = StatusLineModel(walk: { _ in [] }, displayName: { _ in nil }, folderWatcher: nil)

    await StatusLineFolderFollow.start(
      Self.follow(folder.path, watcher: environment), model: model, hostWatcher: environment,
      warning: RecordedWarnings().warning)

    #expect(model.folderWatcher == nil)
    #expect(environment.states.isEmpty)
  }

  @Test func theWarningOfTheProcessIsOneInstance() {
    #expect(StatusLineWatcherWarning.shared === StatusLineWatcherWarning.shared)
  }

  // MARK: - The case of the audit

  @Test func aBranchChangeInATerminalWhileTheAgentIsIdleShowsTheNewBranch() async throws {
    let folder = try TemporaryFolder()
    try folder.makeRepository()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let model = StatusLineModel(walk: { _ in [] }, displayName: { _ in nil }, folderWatcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(model.git?.branch == "main")

    // The user changes the branch in a terminal. No turn ends, and the view
    // asks for no read: only the event of the change reads the folder.
    try Self.git(["checkout", "-q", "-b", "feature"], in: folder.path)
    events.give(changeAt: URL(filePath: folder.path + "/.git/HEAD"))

    await Self.wait(for: model) { $0.git?.branch == "feature" }
  }

  /// Runs `git` in a folder, as a person in a terminal does, with no
  /// configuration of the user and no signature of a commit.
  static func git(_ arguments: [String], in folder: String) throws {
    let process = Process()
    process.executableURL = URL(filePath: "/usr/bin/git")
    process.arguments = [
      "-c", "user.name=Status Line Test", "-c", "user.email=status-line@example.invalid", "-c", "commit.gpgsign=false",
    ] + arguments
    process.currentDirectoryURL = URL(filePath: folder, directoryHint: .isDirectory)
    process.environment = ["GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null", "HOME": folder]
    try process.run()
    process.waitUntilExit()
    try #require(process.terminationStatus == 0, "git \(arguments.joined(separator: " "))")
  }
}
