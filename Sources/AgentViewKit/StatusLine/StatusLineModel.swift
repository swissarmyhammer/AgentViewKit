import FolderWatch
import Foundation

/// The live folder data of the status line: the git state and the files of
/// the working folder of the session, and the display names of its folders
/// (D194 (f), (j)).
///
/// The model reads the data off the main actor through a
/// ``StatusLineGitProbing``. It reads all the data when it follows a folder
/// and when the view asks (``refresh()``), such as at the end of each turn.
///
/// The model watches only for what the line shows live: the branch and the
/// change counts of a repository. After a read that finds a repository, it
/// watches the folders of that repository through the ``FolderWatcher`` of
/// the host, and reads the git state again after their changes, at most one
/// time in each ``refreshInterval``. The files and the display names are not
/// read at a change.
///
/// What it watches:
/// - The repository root, and the git folder when it is not below the root
///   (a linked work tree, a submodule).
/// - Only the git folder when the root is `/`, the home folder of the user
///   or a folder above the home folder: a watch of such a root gives the
///   events of the whole computer or of all the files of the user, and the
///   app never becomes idle. A change of a file of such a repository shows at
///   the next change of its git folder, or at the end of a turn.
/// - Nothing outside a repository.
///
/// The root is known only from a read, so the watch starts after the first
/// read. FSEvents can start a stream that gives no event for some seconds.
/// Thus the model reads the git state again when FSEvents proves the stream
/// (``FolderCompareReason/live``), or at once when a watch of the same
/// folder proved it before: a change between the read and the proof is then
/// read too.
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

  /// Whether the model gets the changes of the repository from FSEvents.
  /// When it does not, the line reads the folder only when the view asks,
  /// such as at the end of each turn.
  public private(set) var watchState = StatusLineWatchState.off

  /// The shortest time between two reads that changes of the folder cause,
  /// so that a program that writes all the time, such as a build, costs at
  /// most one read in each such time.
  nonisolated public static let refreshInterval = Duration.seconds(1)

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

  /// The home folder of the user: no watch covers it.
  @ObservationIgnored private let homeFolder: String

  /// The clock of the pause between two reads of changes.
  @ObservationIgnored private let clock: any Clock<Duration>

  /// The pause after a read of a change.
  @ObservationIgnored private let pause: Duration

  /// Reads the state of a watch. It takes a lock of FolderWatch, so only
  /// ``StatusLineFolderWatches`` calls it, off the main actor.
  @ObservationIgnored private let readState: @Sendable (WatchedFolder) -> FolderWatchState

  @ObservationIgnored private var ignoreSubmodules = false

  /// The number of the newest read of the git state.
  @ObservationIgnored private var gitReadCount = 0

  /// The number of the newest read of all the data.
  @ObservationIgnored private var fullReadCount = 0

  /// The watches of the followed repository, or `nil` before the first one.
  @ObservationIgnored private var watches: StatusLineFolderWatches?

  /// The count of the stops of the watches: a report of stopped watches
  /// changes nothing.
  @ObservationIgnored private var watchGeneration = 0

  /// The number of the newest report of ``watches`` that the model took.
  @ObservationIgnored private var watchRevision = 0

  /// Whether a change came after the start of the running read loop.
  @ObservationIgnored private(set) var isReadPending = false

  /// The read loop of the changes, or `nil` when no read of a change runs.
  /// One loop reads for all the batches that come while it reads.
  @ObservationIgnored private var readLoop: Task<Void, Never>?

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
  public convenience init(
    probe: any StatusLineGitProbing = LibGit2StatusLineProbe(),
    walk: @escaping @Sendable (String) -> [String] = { StatusLineFolderWalk.files(in: $0) },
    displayName: @escaping @Sendable (String) -> String? = { StatusLineDirectory.finderDisplayName(of: $0) },
    folderWatcher: FolderWatcher?
  ) {
    self.init(
      probe: probe, walk: walk, displayName: displayName, folderWatcher: folderWatcher,
      homeFolder: UserHomeFolder.path, clock: ContinuousClock(), pause: Self.refreshInterval,
      readState: { $0.state })
  }

  /// Makes a model with the home folder, the time and the watch states of
  /// the caller. A test gives its own.
  ///
  /// - Parameters:
  ///   - probe: The source of the git state.
  ///   - walk: The walk of a folder outside a repository.
  ///   - displayName: The display name of a folder.
  ///   - folderWatcher: The watcher of the folder, or `nil`.
  ///   - homeFolder: The home folder of the user.
  ///   - clock: The clock of the pause between two reads of changes.
  ///   - pause: The pause after a read of a change.
  ///   - readState: Reads the state of a watch.
  init(
    probe: any StatusLineGitProbing,
    walk: @escaping @Sendable (String) -> [String],
    displayName: @escaping @Sendable (String) -> String?,
    folderWatcher: FolderWatcher?,
    homeFolder: String,
    clock: any Clock<Duration>,
    pause: Duration,
    readState: @escaping @Sendable (WatchedFolder) -> FolderWatchState
  ) {
    self.probe = probe
    self.walk = walk
    self.displayName = displayName
    self.folderWatcher = folderWatcher
    self.homeFolder = homeFolder
    self.clock = clock
    self.pause = pause
    self.readState = readState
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
    readLoop?.cancel()
    // The watches stop off the main actor: a stop takes a lock of
    // FolderWatch.
    if let watches {
      Task { await watches.stop() }
    }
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
  /// watches need their own proof, and the proof reads the git state again.
  ///
  /// - Parameter watcher: The watcher.
  public func use(_ watcher: FolderWatcher) async {
    guard folderWatcher != nil || takesHostWatcher, folderWatcher !== watcher else { return }
    folderWatcher = watcher
    await stopWatches()
    await watchRepository()
  }

  /// Follows a folder: reads its data, then watches its repository for
  /// changes.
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
      await stopWatches()
    }
    await refresh()
  }

  /// Reads all the data of the folder again. A read that a newer read or a
  /// new folder replaces changes nothing. After the read, the model watches
  /// the folders of the repository that the read found, and tries again each
  /// watch that FSEvents could not start.
  public func refresh() async {
    gitReadCount += 1
    fullReadCount += 1
    let gitRead = gitReadCount
    let fullRead = fullReadCount
    guard let folder else {
      git = nil
      files = nil
      displayNames = [:]
      return
    }
    let probe = probe
    let walk = walk
    let displayName = displayName
    let snapshot = await probe.snapshot(of: folder, ignoreSubmodules: ignoreSubmodules)
    let repositoryFiles = await probe.files(in: folder)
    let files: [String]
    if let repositoryFiles {
      files = repositoryFiles
    } else {
      files = await Self.walk(folder, with: walk)
    }
    let names = await Self.displayNames(above: folder, with: displayName)
    guard fullRead == fullReadCount, folder == self.folder else { return }
    // A change can read a newer git state while this read reads the files.
    if gitRead == gitReadCount, snapshot != git { git = snapshot }
    if files != self.files { self.files = files }
    if names != displayNames { displayNames = names }
    await watchRepository()
  }

  /// Reads the git state again, after a change of the repository.
  private func readGitState() async {
    gitReadCount += 1
    let read = gitReadCount
    guard let folder else { return }
    let snapshot = await probe.snapshot(of: folder, ignoreSubmodules: ignoreSubmodules)
    guard read == gitReadCount, folder == self.folder else { return }
    if snapshot != git { git = snapshot }
    await watchRepository()
  }

  // MARK: - Watch

  /// Watches the folders of the repository of the last read, and stops each
  /// other watch.
  private func watchRepository() async {
    guard let folderWatcher else { return }
    let watches = watches ?? makeWatches(of: folderWatcher)
    self.watches = watches
    let generation = watchGeneration
    let result = await watches.watch(git)
    guard generation == watchGeneration else { return }
    take(result.report)
    if result.needsRead { requestRead() }
  }

  /// Makes the watches of a repository, whose changes read the git state.
  ///
  /// - Parameter folderWatcher: The watcher.
  /// - Returns: The watches.
  private func makeWatches(of folderWatcher: FolderWatcher) -> StatusLineFolderWatches {
    let generation = watchGeneration
    return StatusLineFolderWatches(watcher: folderWatcher, homeFolder: homeFolder, readState: readState) {
      [weak self] report, isChange in
      guard let self, generation == watchGeneration else { return }
      take(report)
      if isChange { requestRead() }
    }
  }

  /// Sets ``watchState`` from a report of the watches, unless a newer report
  /// came before it.
  private func take(_ report: StatusLineFolderWatches.Report) {
    guard report.revision > watchRevision else { return }
    watchRevision = report.revision
    if report.state != watchState { watchState = report.state }
  }

  /// Stops each watch. When the call returns, the watcher holds none.
  private func stopWatches() async {
    let stopped = watches
    watches = nil
    watchGeneration += 1
    watchRevision = 0
    if watchState != .off { watchState = .off }
    await stopped?.stop()
  }

  // MARK: - Changes

  /// Asks for a read of the git state after a change. The first change is
  /// read at once. Each change that comes while that read runs, or in the
  /// ``refreshInterval`` after it, gives one more read after that time, so
  /// the last change is always read.
  func requestRead() {
    isReadPending = true
    guard readLoop == nil else { return }
    let clock = clock
    let pause = pause
    readLoop = Task { [weak self] in
      while await self?.readPendingChange() == true {
        do {
          try await clock.sleep(for: pause)
        } catch {
          // The release of the model cancels the loop.
          break
        }
      }
      self?.readLoop = nil
    }
  }

  /// Reads the git state when a change waits for its read.
  ///
  /// - Returns: `true` when the call read the state.
  private func readPendingChange() async -> Bool {
    guard isReadPending else { return false }
    isReadPending = false
    await readGitState()
    return true
  }

  /// Waits until the read loop of the changes ends. A test reads it.
  func waitForReads() async {
    await readLoop?.value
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
  /// The model watches no folder: it follows no folder in a repository, or
  /// it has no watcher.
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
