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
/// ``FolderWatcher/groupingLatency`` that joins a burst of changes into one read), and
/// when the view asks, such as at the end of each turn.
///
/// FSEvents can start a stream that gives no event for some seconds. Thus
/// the model starts the watch of a folder before its first read, and reads
/// again when FSEvents proves the stream (``FolderCompareReason/live``): a
/// change between the start and the proof is then read too. The same is
/// true when the watched paths change, for example when the first read
/// finds a repository root above the folder.
@MainActor @Observable public final class StatusLineModel {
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
  /// with ``refresh()`` only, or give a watcher with fake events. A host
  /// changes it through the environment (``use(_:)``).
  @ObservationIgnored private(set) var folderWatcher: FolderWatcher?

  /// Whether the model takes the watcher of the environment when it has no
  /// watcher. Only the model that a view makes for itself
  /// (``viewModel()``) takes it. A model of the host with no watcher, or a
  /// model of fixed data, watches no folder.
  @ObservationIgnored private(set) var takesHostWatcher = false

  @ObservationIgnored private var ignoreSubmodules = false
  @ObservationIgnored private var readCount = 0

  /// The watch of each watched path. The release of an entry stops its
  /// watch, and that ends the task that reads its changes.
  @ObservationIgnored private var watches: [String: WatchedFolder] = [:]

  /// The paths whose watch FSEvents could not start at the last try, with
  /// the error of each. A cancelled watch is not a failure, so no value is
  /// `FolderWatchError.cancelled`.
  @ObservationIgnored private var failedPaths: [String: FolderWatchError] = [:]

  /// The count of the changes of the followed folder: a watch that a
  /// different folder started is not kept.
  @ObservationIgnored private var followCount = 0

  /// The task that follows the states of the watcher while a watch
  /// exists, so that ``watchState`` follows a stream change that another
  /// receiver of a shared watcher causes, with no batch for this model.
  @ObservationIgnored private var stateTask: Task<Void, Never>?

  /// Whether a change came after the start of the running read loop.
  @ObservationIgnored private(set) var isReadPending = false

  /// The read loop of the changes, or `nil` when no read of a change runs.
  /// One loop reads for all the batches that come while it reads.
  @ObservationIgnored private var readLoop: Task<Void, Never>?

  private static let logger = Logger(subsystem: "AgentViewKit", category: "StatusLine")

  /// Makes a model.
  ///
  /// - Parameters:
  ///   - probe: The source of the git state, libgit2 by default.
  ///   - walk: The walk of a folder outside a repository.
  ///   - displayName: The display name of a folder, or `nil` for the name
  ///     of the folder. The default is the name that Finder shows
  ///     (``StatusLineDirectory/finderDisplayName(of:)``).
  ///   - folderWatcher: The watcher of the folder. This argument has no
  ///     default value: give the one ``FolderWatcher`` of the host process,
  ///     so that one FSEvents stream watches the folders of all the
  ///     packages of the host. The kit makes no watcher of its own. `nil`
  ///     means "no watch": the model reads the folder only when the view
  ///     asks, such as at the end of each turn. A model made with `nil`
  ///     keeps no watcher: it does not take the watcher of
  ///     `.statusLineFolderWatcher(_:)`. A model made with a watcher takes
  ///     the watcher of `.statusLineFolderWatcher(_:)` of the view that
  ///     shows it, when that watcher is a different one (``use(_:)``).
  public init(
    probe: any StatusLineGitProbing = LibGit2StatusLineProbe(),
    walk: @escaping @Sendable (String) -> [String] = { StatusLineFolderWalk.files(in: $0) },
    displayName: @escaping @Sendable (String) -> String? = { StatusLineDirectory.finderDisplayName(of: $0) },
    folderWatcher: FolderWatcher?
  ) {
    self.probe = probe
    self.walk = walk
    self.displayName = displayName
    self.folderWatcher = folderWatcher
  }

  /// Makes the model that a view makes for itself: it has no watcher, and
  /// takes the watcher of the environment (`.statusLineFolderWatcher(_:)`)
  /// through ``use(_:)``.
  ///
  /// - Returns: The model.
  static func viewModel() -> StatusLineModel {
    let model = StatusLineModel(folderWatcher: nil)
    model.takesHostWatcher = true
    return model
  }

  isolated deinit {
    stateTask?.cancel()
    readLoop?.cancel()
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

  /// Watches with a different watcher, for example the shared watcher of
  /// the host. A model that a view makes for itself takes the watcher. A
  /// model of the host with a watcher takes it too: a status line calls
  /// this function with the watcher of `.statusLineFolderWatcher(_:)`, so
  /// that watcher replaces the watcher of the initializer. A model of the
  /// host with no watcher, or a model of fixed data, keeps none. The new
  /// watches need their own proof, and the proof reads the folder again.
  ///
  /// - Parameter watcher: The watcher.
  public func use(_ watcher: FolderWatcher) async {
    guard folderWatcher != nil || takesHostWatcher, folderWatcher !== watcher else { return }
    folderWatcher = watcher
    stopWatches()
    if let folder {
      await watch(paths: Self.watchedPaths(folder: folder, git: git))
    }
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
    guard let root = git?.root, root != folder, folder != root + "/.git", !folder.hasPrefix(root + "/.git/") else {
      return [folder]
    }
    return [folder, root + "/.git"]
  }

  // MARK: - Watch

  /// Watches some paths, and stops the watch of each other path. A new
  /// path needs a new proof, and its proof reads the folder again (gap (c)).
  /// A path whose watch FSEvents cannot start makes the state
  /// ``StatusLineWatchState/failed(_:)``, and the next read tries again.
  /// A cancel of the task of this call ends the starts of the paths that
  /// are not watched yet. The watches that started before the cancel stay
  /// in `watches` and go on, and the cancel changes no failure: the next
  /// read tries the paths that this call did not watch.
  ///
  /// - Parameter paths: The paths to watch.
  private func watch(paths: [String]) async {
    guard let folderWatcher else { return }
    let wanted = Set(paths)
    for path in watches.keys where !wanted.contains(path) {
      watches[path] = nil
    }
    failedPaths = failedPaths.filter { wanted.contains($0.key) }
    let follow = followCount
    for path in paths where watches[path] == nil {
      do {
        let watched = try await folderWatcher.watch(URL(filePath: path, directoryHint: .isDirectory))
        // A different folder, or a concurrent call, can come during the
        // wait. Then the release of `watched` stops it.
        guard follow == followCount, watches[path] == nil else { continue }
        failedPaths[path] = nil
        watches[path] = watched
        readChanges(of: watched)
        // A path that another watch proved on this stream is live at once,
        // and gets no batch with the reason live. The read of that batch
        // must still come: a change during the read that found the path
        // has no other event.
        if watched.state == .live { requestRead() }
      } catch .cancelled {
        // The task of this call was cancelled (for example the SwiftUI task
        // of the follow, or the read loop), so each next watch throws the
        // same. A cancel is no fault of the watch: the path stays out of
        // `watches` and of `failedPaths`, and the next read tries it again.
        Self.logger.debug(
          "The status line did not start the watch of a folder because the task of the call was cancelled")
        break
      } catch {
        guard follow == followCount else { continue }
        failedPaths[path] = error
        Self.logger.error("The status line cannot watch a folder for changes: \(String(describing: error))")
      }
    }
    followStates(of: folderWatcher)
    updateWatchState()
  }

  /// Follows the states of the watcher while a watch exists.
  ///
  /// - Parameter folderWatcher: The watcher.
  private func followStates(of folderWatcher: FolderWatcher) {
    guard stateTask == nil, !watches.isEmpty else { return }
    let states = folderWatcher.stateChanges()
    stateTask = Task { [weak self] in
      for await _ in states {
        guard let self else { return }
        updateWatchState()
      }
    }
  }

  /// Asks for a read of the folder after a change. A read that runs merges
  /// each change that comes while it runs into one more read, so a burst of
  /// batches during a slow read gives two reads, not one for each batch.
  func requestRead() {
    isReadPending = true
    guard readLoop == nil else { return }
    readLoop = Task { [weak self] in
      while let self, self.isReadPending {
        self.isReadPending = false
        await self.refresh()
      }
      self?.readLoop = nil
    }
  }

  /// Waits until the read loop of the changes ends. A test reads it.
  func waitForReads() async {
    await readLoop?.value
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
        requestRead()
      }
    }
  }

  /// Stops each watch.
  private func stopWatches() {
    watches = [:]
    failedPaths = [:]
    stateTask?.cancel()
    stateTask = nil
    updateWatchState()
  }

  /// Sets ``watchState`` from the states of the watches.
  private func updateWatchState() {
    // The lowest path gives one error in each order of the paths.
    let failure = failedPaths.min { $0.key < $1.key }?.value
    // FolderWatch keeps the marker error of a folder that is not live
    // through a restart of the stream. Thus the line reads the state of each
    // watch directly, and the sign does not hide and show again.
    let state = Self.watchState(of: watches.values.map(\.state), failure: failure)
    if state != watchState { watchState = state }
  }

  /// Joins the states of the watches into one state of the line.
  ///
  /// - Parameters:
  ///   - states: The state of each watch.
  ///   - failure: The error of a watch that FSEvents could not start, or
  ///     `nil`.
  /// - Returns: The state of the line.
  static func watchState(of states: [FolderWatchState], failure: FolderWatchError?) -> StatusLineWatchState {
    if let failure { return .failed(failure) }
    guard !states.isEmpty else { return .off }
    // A refused marker can stay for the whole session, so it shows before a
    // start that waits for its proof; the lowest error number gives one
    // answer in each order of the watches.
    // Each state is named, so a new state of FolderWatch is a compile
    // error here, not a silent "live". A folder that does not exist yet
    // (waitingForFolder) is not live: its changes come only when it is made.
    var errors: [Int32] = []
    var isLive = true
    for state in states {
      switch state {
      case .live:
        continue
      case .notWatched(let failure), .waitingForFolder(let failure):
        isLive = false
        if let failure { errors.append(failure.code) }
      }
    }
    if let error = errors.min() { return .notWatched(markerError: error) }
    return isLive ? .live : .notWatched(markerError: nil)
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
nonisolated public enum StatusLineWatchState: Hashable, Sendable {
  /// The model watches no folder: it follows no folder, or it has no
  /// watcher.
  case off

  /// FSEvents gave no event of a watched folder yet, so a change can be
  /// missed until FSEvents gives one, or until the end of a turn. The value
  /// is the error number of the system when it refused the marker of the
  /// folder, such as `EPERM` for a folder of a different owner, or `nil`.
  /// FolderWatch keeps the error through a restart of the stream until the
  /// first marker result of the new stream, so the value stays through a
  /// restart. The value goes away when a marker is written, when the folder
  /// is live, when the folder is removed (until the system refuses the
  /// marker of the folder above it), or when the path is no longer watched.
  case notWatched(markerError: Int32?)

  /// FSEvents gives the events of each watched folder.
  case live

  /// FSEvents could not start the watch of a folder. The line reads the
  /// folder only when the view asks, such as at the end of each turn, and
  /// each read tries the watch again. The value is the error of the start.
  /// ``StatusLineModel`` never gives `FolderWatchError.cancelled`: a cancel
  /// of the task of a watch is no failure of the watch.
  case failed(FolderWatchError)
}

/// A probe that gives fixed data, for a preview or a gallery image.
nonisolated struct FixedStatusLineProbe: StatusLineGitProbing {
  let snapshot: StatusLineGitSnapshot?
  let files: [String]?

  func snapshot(of folder: String, ignoreSubmodules: Bool) async -> StatusLineGitSnapshot? { snapshot }

  func files(in folder: String) async -> [String]? { files }
}
