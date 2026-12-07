import FolderWatch
import Foundation
import os

/// The live folder data of the status line: the git state and the files of
/// the working folder of the session, and the display names of its folders
/// (D194 (f), (j)).
///
/// The model reads the data off the main actor through a
/// ``StatusLineGitProbing``. It reads again at each batch of changes of the
/// watched folders (``FolderWatcher``, with a grouping latency of
/// ``groupingLatency`` that joins a burst of changes into one read), and
/// when the view asks, such as at the end of each turn.
///
/// FSEvents can start a stream that gives no event for some seconds. Thus
/// the model starts the watch of a folder before its first read, and reads
/// again when FSEvents proves the stream (``FolderCompareReason/live``): a
/// change between the start and the proof is then read too. The same is
/// true when the watched paths change, for example when the first read
/// finds a repository root above the folder.
@MainActor @Observable public final class StatusLineModel {
  /// The grouping latency of the default watcher: 0.5 s.
  ///
  /// Source: card AVK-10 of this kit (01M7JXKZRGBS0269DV9CKWFJ4Q), "FSEvents
  /// with a 0.5 s debounce". TestudoApp D194 (j) asks only that the line
  /// follows the changes "debounced", and gives no time.
  public nonisolated static let groupingLatency = Duration.milliseconds(500)

  /// The watcher of the models that a caller makes with no watcher of its
  /// own. A host that has a ``FolderWatcher`` gives it to ``init(probe:walk:displayName:folderWatcher:)``,
  /// so that one FSEvents stream watches the folders of all its packages.
  public nonisolated static let defaultFolderWatcher = FolderWatcher(groupingLatency: groupingLatency)

  /// The folder that the model follows, or `nil`.
  public private(set) var folder: String?

  /// The git state of the folder, or `nil` outside a repository or before
  /// the first read.
  public private(set) var git: StatusLineGitSnapshot?

  /// The files of the folder, relative to it, or `nil` before the first
  /// read.
  public private(set) var files: [String]?

  /// The display names of the folder and of the folders above it, by path,
  /// for the `directory` module. Empty before the first read.
  public private(set) var displayNames: [String: String] = [:]

  /// Whether the model gets the changes of the folder from FSEvents. When
  /// it does not, the line reads the folder only when the view asks, such as
  /// at the end of each turn.
  public private(set) var watchState = StatusLineWatchState.off

  /// The source of the git state and the files of a repository.
  @ObservationIgnored let probe: any StatusLineGitProbing

  /// The walk of a folder outside a repository.
  @ObservationIgnored let walk: @Sendable (String) -> [String]

  /// The display name of a folder, or `nil` for the name of the folder.
  @ObservationIgnored let displayName: @Sendable (String) -> String?

  /// The watcher of the folder, or `nil` to watch no folder. Tests read
  /// with ``refresh()`` only, or give a watcher with fake events.
  @ObservationIgnored let folderWatcher: FolderWatcher?

  @ObservationIgnored private var ignoreSubmodules = false
  @ObservationIgnored private var readCount = 0

  /// The watch of each watched path. The release of an entry stops its
  /// watch, and that ends the task that reads its changes.
  @ObservationIgnored private var watches: [String: WatchedFolder] = [:]

  /// The paths whose watch FSEvents could not start at the last try.
  @ObservationIgnored private var failedPaths: Set<String> = []

  /// The count of the changes of the followed folder: a watch that a
  /// different folder started is not kept.
  @ObservationIgnored private var followCount = 0

  private static let logger = Logger(subsystem: "AgentViewKit", category: "StatusLine")

  /// Makes a model.
  ///
  /// - Parameters:
  ///   - probe: The source of the git state, libgit2 by default.
  ///   - walk: The walk of a folder outside a repository.
  ///   - displayName: The display name of a folder, or `nil` for the name
  ///     of the folder. The default is the name that Finder shows
  ///     (``StatusLineDirectory/finderDisplayName(of:)``).
  ///   - folderWatcher: The watcher of the folder, or `nil` to watch no
  ///     folder. The default is ``defaultFolderWatcher``.
  public init(
    probe: any StatusLineGitProbing = LibGit2StatusLineProbe(),
    walk: @escaping @Sendable (String) -> [String] = { StatusLineFolderWalk.files(in: $0) },
    displayName: @escaping @Sendable (String) -> String? = { StatusLineDirectory.finderDisplayName(of: $0) },
    folderWatcher: FolderWatcher? = StatusLineModel.defaultFolderWatcher
  ) {
    self.probe = probe
    self.walk = walk
    self.displayName = displayName
    self.folderWatcher = folderWatcher
  }

  /// Makes a model with fixed data, for a preview or a gallery image: each
  /// read gives the same data, and the model watches no folder.
  ///
  /// - Parameters:
  ///   - folder: The folder.
  ///   - git: The git state, or `nil` outside a repository.
  ///   - files: The files of the folder.
  ///   - displayNames: The display names of the folders, by path. A folder
  ///     with no entry shows its name.
  public convenience init(
    fixedFolder folder: String, git: StatusLineGitSnapshot?, files: [String], displayNames: [String: String] = [:]
  ) {
    self.init(
      probe: FixedStatusLineProbe(snapshot: git, files: git == nil ? nil : files), walk: { _ in files },
      displayName: { displayNames[$0] }, folderWatcher: nil)
    self.folder = folder
    self.git = git
    self.files = files
    self.displayNames = displayNames
  }

  /// Follows a folder: watches it for changes, then reads its data.
  ///
  /// - Parameters:
  ///   - folder: The folder, or `nil` to follow no folder.
  ///   - ignoreSubmodules: `true` to leave submodule changes out of the git
  ///     counts.
  public func follow(_ folder: String?, ignoreSubmodules: Bool) async {
    let changed = folder != self.folder || ignoreSubmodules != self.ignoreSubmodules
    guard changed || git == nil && files == nil else { return }
    self.folder = folder
    self.ignoreSubmodules = ignoreSubmodules
    if changed {
      git = nil
      files = nil
      displayNames = [:]
      followCount += 1
      stopWatches()
    }
    // The watch starts before the first read, so that the read or the
    // read at the proof finds each change after the start (gap (a) of the
    // card of the move to FolderWatch).
    if let folder {
      await watch(paths: [folder])
    }
    await refresh()
  }

  /// Reads the data of the folder again. A read that a newer read or a new
  /// folder replaces changes nothing. After the read, the model watches the
  /// paths that the read needs (``watchedPaths(folder:git:)``), and tries
  /// again each watch that FSEvents could not start.
  public func refresh() async {
    readCount += 1
    let read = readCount
    guard let folder else {
      git = nil
      files = nil
      displayNames = [:]
      return
    }
    let probe = probe
    let walk = walk
    let displayName = displayName
    let ignoreSubmodules = ignoreSubmodules
    let snapshot = await probe.snapshot(of: folder, ignoreSubmodules: ignoreSubmodules)
    let repositoryFiles = await probe.files(in: folder)
    let files: [String]
    if let repositoryFiles {
      files = repositoryFiles
    } else {
      files = await Self.walk(folder, with: walk)
    }
    let names = await Self.displayNames(above: folder, with: displayName)
    guard read == readCount, folder == self.folder else { return }
    if snapshot != git { git = snapshot }
    if files != self.files { self.files = files }
    if names != displayNames { displayNames = names }
    await watch(paths: Self.watchedPaths(folder: folder, git: snapshot))
  }

  /// The paths that the model watches: the folder, and the git folder of
  /// a repository root above it.
  static func watchedPaths(folder: String, git: StatusLineGitSnapshot?) -> [String] {
    guard let root = git?.root, root != folder, !folder.hasPrefix(root + "/.git") else { return [folder] }
    return [folder, root + "/.git"]
  }

  // MARK: - Watch

  /// Watches some paths, and stops the watch of each other path. A new
  /// path needs a new proof, and its proof reads the folder again (gap (c)).
  /// A path whose watch FSEvents cannot start makes the state
  /// ``StatusLineWatchState/failed``, and the next read tries again.
  ///
  /// - Parameter paths: The paths to watch.
  private func watch(paths: [String]) async {
    guard let folderWatcher else { return }
    let wanted = Set(paths)
    for path in watches.keys where !wanted.contains(path) {
      watches[path] = nil
    }
    failedPaths.formIntersection(wanted)
    let follow = followCount
    for path in paths where watches[path] == nil {
      do {
        let watched = try await folderWatcher.watch(URL(filePath: path, directoryHint: .isDirectory))
        // A different folder, or a concurrent call, can come during the
        // wait. Then the release of `watched` stops it.
        guard follow == followCount, watches[path] == nil else { continue }
        failedPaths.remove(path)
        watches[path] = watched
        readChanges(of: watched)
      } catch {
        guard follow == followCount else { continue }
        failedPaths.insert(path)
        Self.logger.error("The status line cannot watch a folder for changes: \(String(describing: error))")
      }
    }
    updateWatchState()
  }

  /// Reads the folder again at each batch of changes of a watch, until the
  /// watch stops. The task holds only the changes, not the watch, so the
  /// release of the watch ends the task.
  ///
  /// - Parameter watched: The watch.
  private func readChanges(of watched: WatchedFolder) {
    let changes = watched.changes
    Task { [weak self] in
      for await _ in changes {
        guard let self else { return }
        updateWatchState()
        await refresh()
      }
    }
  }

  /// Stops each watch.
  private func stopWatches() {
    watches = [:]
    failedPaths = []
    updateWatchState()
  }

  /// Sets ``watchState`` from the states of the watches.
  private func updateWatchState() {
    let state = Self.watchState(of: watches.values.map(\.state), failed: !failedPaths.isEmpty)
    if state != watchState { watchState = state }
  }

  /// Joins the states of the watches into one state of the line.
  ///
  /// - Parameters:
  ///   - states: The state of each watch.
  ///   - failed: Whether FSEvents could not start a watch.
  /// - Returns: The state of the line.
  static func watchState(of states: [FolderWatchState], failed: Bool) -> StatusLineWatchState {
    if failed { return .failed }
    guard !states.isEmpty else { return .off }
    for state in states {
      if case .notWatched(let failure) = state { return .notWatched(markerError: failure?.code) }
    }
    return .live
  }

  // MARK: - Reads

  /// Reads the display names of a folder and of the folders above it, off
  /// the main actor: a display name reads the file system.
  @concurrent private static func displayNames(
    above folder: String, with displayName: @Sendable (String) -> String?
  ) async -> [String: String] {
    let folders = StatusLineDirectory.folders(above: folder)
    return Dictionary(uniqueKeysWithValues: folders.compactMap { path in displayName(path).map { (path, $0) } })
  }

  @concurrent private static func walk(_ folder: String, with walk: @Sendable (String) -> [String]) async -> [String] {
    walk(folder)
  }
}

/// Whether a ``StatusLineModel`` gets the changes of its folder from
/// FSEvents.
public enum StatusLineWatchState: Hashable, Sendable {
  /// The model watches no folder: it follows no folder, or it has no
  /// watcher.
  case off

  /// FSEvents gave no event of a watched folder yet, so a change can be
  /// missed until FSEvents gives one, or until the end of a turn. The value
  /// is the error number of the system when it refused the marker of the
  /// folder, such as `EPERM` for a folder of a different owner, or `nil`.
  case notWatched(markerError: Int32?)

  /// FSEvents gives the events of each watched folder.
  case live

  /// FSEvents could not start the watch of a folder. The line reads the
  /// folder only when the view asks, such as at the end of each turn, and
  /// each read tries the watch again.
  case failed
}

/// A probe that gives fixed data, for a preview or a gallery image.
nonisolated struct FixedStatusLineProbe: StatusLineGitProbing {
  let snapshot: StatusLineGitSnapshot?
  let files: [String]?

  func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? { snapshot }

  func files(in folder: String) async -> [String]? { files }
}
