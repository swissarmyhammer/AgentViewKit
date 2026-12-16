import FolderWatch
import Foundation
import os

/// The watches of the folders of one repository, for a ``StatusLineModel``.
///
/// Each call of FolderWatch that takes its lock, which the queue of the
/// events also holds, runs on this actor: a watch, its stop and the read of
/// its state. Thus a busy writer never makes the main actor wait. The actor
/// sends the state of the line to the model as a ``Report``.
actor StatusLineFolderWatches {
  /// The state of the line at one time.
  struct Report: Sendable {
    /// A higher number is a newer state.
    let revision: Int

    let state: StatusLineWatchState
  }

  /// The watcher of the host.
  private let watcher: FolderWatcher

  /// The home folder of the user.
  private let homeFolder: String

  /// Reads the state of a watch.
  private let readState: @Sendable (WatchedFolder) -> FolderWatchState

  /// Gives a report to the model; `true` when files changed.
  private let receive: @MainActor @Sendable (Report, _ isChange: Bool) -> Void

  /// The paths of the last call of ``watch(_:)``.
  private var wanted: Set<String> = []

  /// The watch of each watched path. The release of an entry stops its
  /// watch, and that ends the task that reads its changes.
  private var watches: [String: WatchedFolder] = [:]

  /// The paths whose watch FSEvents could not start at the last try, with
  /// the error of each. A cancelled watch is not a failure, so no value is
  /// `FolderWatchError.cancelled`.
  private var failedPaths: [String: FolderWatchError] = [:]

  /// The task that follows the states of the watcher while a watch exists,
  /// so that the state of the line follows a stream change that another
  /// receiver of a shared watcher causes, with no batch for these watches.
  private var stateTask: Task<Void, Never>?

  private var revision = 0
  private var isStopped = false

  private static let logger = Logger(subsystem: "AgentViewKit", category: "StatusLine")

  /// Makes the watches.
  ///
  /// - Parameters:
  ///   - watcher: The watcher of the host.
  ///   - homeFolder: The home folder of the user.
  ///   - readState: Reads the state of a watch.
  ///   - receive: Gets each report that no call returns.
  init(
    watcher: FolderWatcher, homeFolder: String,
    readState: @escaping @Sendable (WatchedFolder) -> FolderWatchState,
    receive: @escaping @MainActor @Sendable (Report, _ isChange: Bool) -> Void
  ) {
    self.watcher = watcher
    self.homeFolder = homeFolder
    self.readState = readState
    self.receive = receive
  }

  /// Watches the folders of a repository, and stops the watch of each other
  /// folder. A path whose watch FSEvents cannot start makes the state
  /// ``StatusLineWatchState/failed(_:)``, and the next call tries again. A
  /// cancel of the task of this call ends the starts of the paths that are
  /// not watched yet. The watches that started before the cancel go on, and
  /// the cancel changes no failure.
  ///
  /// - Parameter repository: The git state of the repository, or `nil` to
  ///   watch nothing.
  /// - Returns: The state after the call, and `true` when a new watch is
  ///   live at once: another watch proved its folder on this stream, so no
  ///   batch with the reason live comes for it, and the caller reads again
  ///   for a change that came before the watch.
  func watch(_ repository: StatusLineGitSnapshot?) async -> (report: Report, needsRead: Bool) {
    let paths = isStopped ? [] : repository.map { Self.paths(of: $0, homeFolder: homeFolder) } ?? []
    wanted = Set(paths)
    for path in watches.keys where !wanted.contains(path) {
      watches[path] = nil
    }
    failedPaths = failedPaths.filter { wanted.contains($0.key) }
    var needsRead = false
    for path in paths where watches[path] == nil {
      do {
        let watched = try await watcher.watch(URL(filePath: path, directoryHint: .isDirectory))
        // A stop, or a later call, can come during the wait. Then the
        // release of `watched` stops it.
        guard wanted.contains(path), watches[path] == nil else { continue }
        failedPaths[path] = nil
        watches[path] = watched
        readChanges(of: watched)
        if readState(watched) == .live { needsRead = true }
      } catch .cancelled {
        // Each next watch of this task throws the same. A cancel is no fault
        // of the watch: the next call tries the path again.
        Self.logger.debug(
          "The status line did not start the watch of a folder because the task of the call was cancelled")
        break
      } catch {
        guard wanted.contains(path) else { continue }
        failedPaths[path] = error
        Self.logger.error("The status line cannot watch a folder for changes: \(String(describing: error))")
      }
    }
    followStates()
    return (report(), needsRead)
  }

  /// Stops each watch. A later ``watch(_:)`` watches nothing.
  func stop() {
    isStopped = true
    wanted = []
    watches = [:]
    failedPaths = [:]
    stateTask?.cancel()
    stateTask = nil
  }

  /// The folders to watch for a repository: its root, and its git folder
  /// when that is not below the root. No folder is `/`, the home folder or a
  /// folder above the home folder, because a watch gives the events of each
  /// folder below it. Thus a repository rooted there has a watch of its git
  /// folder only.
  ///
  /// - Parameters:
  ///   - repository: The git state.
  ///   - homeFolder: The home folder of the user.
  /// - Returns: The paths.
  static func paths(of repository: StatusLineGitSnapshot, homeFolder: String) -> [String] {
    let root = repository.root
    let gitFolder = repository.gitFolder ?? (root as NSString).appendingPathComponent(".git")
    // The compare is of the paths on the disk: a symbolic link to the home
    // folder is the home folder.
    func onDisk(_ path: String) -> String {
      FolderWatcher.eventPath(of: URL(filePath: path, directoryHint: .isDirectory))
    }
    func holds(_ folder: String, _ other: String) -> Bool {
      other == folder || other.hasPrefix(folder.hasSuffix("/") ? folder : folder + "/")
    }
    let home = onDisk(homeFolder)
    let rootOnDisk = onDisk(root)
    let gitFolderOnDisk = onDisk(gitFolder)
    let watchesRoot = !holds(rootOnDisk, home)
    var paths = watchesRoot ? [root] : []
    if !holds(gitFolderOnDisk, home), !(watchesRoot && holds(rootOnDisk, gitFolderOnDisk)) {
      paths.append(gitFolder)
    }
    return paths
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

  /// Makes a report of the state now.
  private func report() -> Report {
    revision += 1
    // The lowest path gives one error in each order of the paths.
    let failure = failedPaths.min { $0.key < $1.key }?.value
    // FolderWatch keeps the marker error of a folder that is not live
    // through a restart of the stream. Thus the line reads the state of each
    // watch directly, and the sign does not hide and show again.
    return Report(revision: revision, state: Self.watchState(of: watches.values.map(readState), failure: failure))
  }

  /// Sends the state now to the model.
  private func send(isChange: Bool) async {
    guard !isStopped else { return }
    await receive(report(), isChange)
  }

  /// Follows the states of the watcher while a watch exists.
  private func followStates() {
    guard stateTask == nil, !watches.isEmpty else { return }
    let states = watcher.stateChanges()
    stateTask = Task { [weak self] in
      for await _ in states {
        guard let self else { return }
        await send(isChange: false)
      }
    }
  }

  /// Tells the model of each batch of changes of a watch, until the watch
  /// stops. The task holds only the changes, not the watch, so the release
  /// of the watch ends the task.
  private func readChanges(of watched: WatchedFolder) {
    let changes = watched.changes
    Task { [weak self] in
      for await _ in changes {
        guard let self else { return }
        await send(isChange: true)
      }
    }
  }
}
