@testable import AgentViewKit
import Darwin
import FolderWatch
import FolderWatchTestSupport
import Foundation
import Observation
import Synchronization
import Testing

/// The watch of the folder of the status line through FolderWatch (D194
/// (j)). Each test gives the FSEvents events itself (``GivenFolderEvents``)
/// and ends no pause of the markers (``GivenClock``), so no test waits for an
/// event of fseventsd or for a time. A test waits for a change of the model
/// with `Observations`, which has no time limit and does not poll.
@MainActor @Suite struct StatusLineWatchTests {
  /// A probe whose answers the test changes, and that records the watched
  /// folders of the watcher at each read.
  nonisolated final class RecordingProbe: StatusLineGitProbing {
    struct State: Sendable {
      var snapshot: StatusLineGitSnapshot?
      var watchedAtRead: [Int] = []
    }

    let state: Mutex<State>
    let watcher: FolderWatcher

    init(snapshot: StatusLineGitSnapshot?, watcher: FolderWatcher) {
      state = Mutex(State(snapshot: snapshot))
      self.watcher = watcher
    }

    func set(branch: String) {
      state.withLock { $0.snapshot?.branch = branch }
    }

    var watchedAtRead: [Int] { state.withLock { $0.watchedAtRead } }

    func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? {
      let watched = watcher.states.count
      return state.withLock { state in
        state.watchedAtRead.append(watched)
        return state.snapshot
      }
    }

    func files(in folder: String) async -> [String]? { [] }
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

    deinit {
      try? FileManager.default.removeItem(atPath: path)
    }
  }

  /// Makes a watcher with given events and a clock that the test ends.
  static func makeWatcher(_ events: any FolderEventService) -> FolderWatcher {
    FolderWatcher(events: events, groupingLatency: StatusLineModel.groupingLatency, clock: GivenClock())
  }

  /// Makes a model with a probe and a watcher.
  static func makeModel(probe: any StatusLineGitProbing, watcher: FolderWatcher) -> StatusLineModel {
    StatusLineModel(probe: probe, walk: { _ in [] }, displayName: { _ in nil }, folderWatcher: watcher)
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

  // MARK: - Gaps of the old watcher

  @Test func theWatchStartsBeforeTheFirstRead() async throws {
    let folder = try TemporaryFolder()
    let watcher = Self.makeWatcher(GivenFolderEvents())
    let probe = RecordingProbe(snapshot: StatusLineGitSnapshot(root: folder.path, branch: "main"), watcher: watcher)
    let model = Self.makeModel(probe: probe, watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    #expect(probe.watchedAtRead.first == 1)
    #expect(model.watchState == .notWatched(markerError: nil))
  }

  @Test func aChangeBeforeTheProofIsReadAtTheProof() async throws {
    let folder = try TemporaryFolder()
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let probe = RecordingProbe(snapshot: StatusLineGitSnapshot(root: folder.path, branch: "main"), watcher: watcher)
    let model = Self.makeModel(probe: probe, watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    // A change that FSEvents does not give: the stream is not proved yet.
    probe.set(branch: "feature")
    _ = await events.nextMarker()

    events.give(markerOf: folder.url)

    await Self.wait(for: model) { $0.git?.branch == "feature" && $0.watchState == .live }
  }

  @Test func aRootAboveTheFolderAddsAWatchOfItsGitFolderAndItsProofReadsAgain() async throws {
    let root = try TemporaryFolder()
    let sources = root.path + "/Sources"
    let gitFolder = root.path + "/.git"
    for path in [sources, gitFolder] {
      try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
    }
    let events = GivenFolderEvents()
    let watcher = Self.makeWatcher(events)
    let probe = RecordingProbe(snapshot: StatusLineGitSnapshot(root: root.path, branch: "main"), watcher: watcher)
    let model = Self.makeModel(probe: probe, watcher: watcher)

    await model.follow(sources, ignoreSubmodules: false)

    #expect(Set(watcher.states.keys.map { $0.path(percentEncoded: false) }) == [sources + "/", gitFolder + "/"])
    probe.set(branch: "feature")
    events.give(markerOf: URL(filePath: gitFolder, directoryHint: .isDirectory))
    await Self.wait(for: model) { $0.git?.branch == "feature" }
  }

  @Test func aStreamThatCannotStartReachesTheViewAsAState() async throws {
    let folder = try TemporaryFolder()
    let events = QuietFolderEvents(refusingStarts: true)
    let watcher = Self.makeWatcher(events)
    let snapshot = StatusLineGitSnapshot(root: folder.path, branch: "main")
    let model = Self.makeModel(probe: RecordingProbe(snapshot: snapshot, watcher: watcher), watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    #expect(model.watchState == .failed)
    #expect(model.git == snapshot)
    let starts = events.startCount
    await model.refresh()
    #expect(events.startCount > starts)
  }

  @Test func aRefusedMarkerGivesItsErrorNumber() async throws {
    let folder = try TemporaryFolder()
    let watcher = Self.makeWatcher(GivenFolderEvents(refusingMarkersWith: FolderMarkerFailure(code: EPERM)))
    let model = Self.makeModel(probe: RecordingProbe(snapshot: nil, watcher: watcher), watcher: watcher)

    await model.follow(folder.path, ignoreSubmodules: false)

    await Self.wait(for: model) { $0.watchState == .notWatched(markerError: EPERM) }
  }

  @Test func followOfNoFolderStopsTheWatch() async throws {
    let folder = try TemporaryFolder()
    let watcher = Self.makeWatcher(GivenFolderEvents())
    let model = Self.makeModel(probe: RecordingProbe(snapshot: nil, watcher: watcher), watcher: watcher)
    await model.follow(folder.path, ignoreSubmodules: false)
    #expect(watcher.states.count == 1)

    await model.follow(nil, ignoreSubmodules: false)

    #expect(watcher.states.isEmpty)
    #expect(model.watchState == .off)
  }

  @Test func theStateOfTheLineJoinsTheStatesOfTheWatches() {
    #expect(StatusLineModel.watchState(of: [], failed: false) == .off)
    #expect(StatusLineModel.watchState(of: [.live, .live], failed: false) == .live)
    #expect(StatusLineModel.watchState(of: [.live, .notWatched(nil)], failed: false) == .notWatched(markerError: nil))
    let refused = FolderMarkerFailure(code: EPERM)
    #expect(StatusLineModel.watchState(of: [.notWatched(refused)], failed: false) == .notWatched(markerError: EPERM))
    #expect(StatusLineModel.watchState(of: [.live], failed: true) == .failed)
  }

  // MARK: - The case of the audit

  @Test func aBranchChangeInATerminalWhileTheAgentIsIdleShowsTheNewBranch() async throws {
    let folder = try TemporaryFolder()
    try Self.git(["init", "-q", "-b", "main"], in: folder.path)
    try Self.git(["commit", "-q", "--allow-empty", "-m", "first"], in: folder.path)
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
