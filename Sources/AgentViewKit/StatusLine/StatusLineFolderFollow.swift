import FolderWatch
import FoundationModelsACPClient
import SwiftUI
import os

extension StatusLineDefinition {
  /// The modules that show the data of the working folder that a
  /// ``StatusLineModel`` reads: the display names, the git state and the
  /// files.
  static let folderModules: Set<String> = Set(
    [StatusLineModuleID.directory, .gitBranch, .gitStatus, .gitState, .languages].map(\.rawValue))

  /// Whether the format of the definition shows a module that needs the
  /// data of the working folder (``folderModules``).
  ///
  /// A definition with no such module, such as the default status bar,
  /// reads no git state and watches no folder.
  var readsFolder: Bool {
    !format.references.isDisjoint(with: Self.folderModules)
  }
}

/// The key of the folder task of a status line or a status bar.
///
/// The type is internal for tests: a test makes a key and gives it to
/// ``StatusLineFolderFollow/start(_:model:hostWatcher:warning:)``.
struct StatusLineFollow: Equatable {
  /// The folder to follow, or `nil` to follow no folder.
  let folder: String?

  /// Whether the git counts leave out the changes of submodules.
  let ignoreSubmodules: Bool

  /// The identity of the watcher of the host, or `nil` for the watcher of
  /// the model.
  let watcher: ObjectIdentifier?
}

/// The warning that a status line follows a folder with no watcher: the
/// host gave no ``FolderWatcher`` to the views. The kit makes no watcher of
/// its own, so the line does not watch the folder. The process logs the
/// warning one time (``shared``), to `os_log` at the level `.warning`.
nonisolated final class StatusLineWatcherWarning: Sendable {
  /// The text of the warning. It names the fix.
  static let message =
    "A status line follows a folder with no FolderWatcher in the environment, so it does not watch the folder"
    + " and reads it only at the end of each turn. Fix: the host gives its FolderWatcher with"
    + " .statusLineFolderWatcher(_:)."

  /// The warning of the process, to the log of the status line: `os_log`
  /// at the level `.warning`, subsystem `AgentViewKit`, category
  /// `StatusLine`. Each status line of the process uses this one instance.
  static let shared = StatusLineWatcherWarning { message in
    Logger(subsystem: "AgentViewKit", category: "StatusLine").warning("\(message, privacy: .public)")
  }

  /// Whether the warning is in the log.
  private let isLogged = OSAllocatedUnfairLock(initialState: false)

  /// Writes the text to the log.
  private let log: @Sendable (String) -> Void

  /// Makes a warning.
  ///
  /// - Parameter log: Writes the text to the log. A test records it.
  init(log: @escaping @Sendable (String) -> Void) {
    self.log = log
  }

  /// Logs the warning if it is not in the log.
  ///
  /// - Returns: `true` when this call logged the warning.
  @discardableResult func warn() -> Bool {
    let isFirst = isLogged.withLock { isLogged in
      defer { isLogged = true }
      return !isLogged
    }
    if isFirst { log(Self.message) }
    return isFirst
  }
}

/// Keeps the folder data of a status line or a status bar current (D194
/// (j)): the model follows the working folder of the session while the
/// definition shows a module that needs it, and reads the folder again at
/// the end of each turn.
///
/// The type is internal for tests: a test calls
/// ``start(_:model:hostWatcher:warning:)`` with no view.
struct StatusLineFolderFollow: ViewModifier {
  /// The session.
  let session: SessionModel

  /// The folder data.
  let model: StatusLineModel

  /// The definition that the view shows.
  let definition: StatusLineDefinition

  /// The watcher of the host, or `nil` when the host gave none.
  @Environment(\.statusLineFolderWatcher) private var folderWatcher

  func body(content: Content) -> some View {
    let follow = StatusLineFollow(
      folder: definition.readsFolder ? StatusLineView.folder(of: session) : nil,
      ignoreSubmodules: definition.gitStatus.ignoreSubmodules,
      watcher: folderWatcher.map(ObjectIdentifier.init))
    content
      .task(id: follow) {
        await Self.start(follow, model: model, hostWatcher: folderWatcher, warning: .shared)
      }
      .onChange(of: session.isRunning) { _, isRunning in
        // The end of each turn reads the folder again (D194 (j)).
        guard !isRunning else { return }
        Task { await model.refresh() }
      }
  }

  /// Starts the folder task: gives the watcher of the host to the model,
  /// then follows the folder. A model that a view makes for itself and that
  /// follows a folder with no watcher of the host logs `warning`, and
  /// watches no folder: the kit makes no ``FolderWatcher`` of its own.
  ///
  /// A watcher in the environment replaces the watcher of the model
  /// (``StatusLineModel/use(_:)``), also the watcher that the host gave to
  /// a model of its own. A model of the host made with no watcher keeps no
  /// watcher. When the environment has no watcher (`nil`), the model keeps
  /// the watcher that it has: a moment with no value in the environment
  /// does not stop a live watch.
  ///
  /// - Parameters:
  ///   - follow: The key of the task.
  ///   - model: The folder data.
  ///   - hostWatcher: The watcher of the environment, or `nil`.
  ///   - warning: The warning of a line with no watcher.
  static func start(
    _ follow: StatusLineFollow, model: StatusLineModel, hostWatcher: FolderWatcher?,
    warning: StatusLineWatcherWarning
  ) async {
    if let hostWatcher {
      await model.use(hostWatcher)
    } else if follow.folder != nil, model.takesHostWatcher, model.folderWatcher == nil {
      warning.warn()
    }
    await model.follow(follow.folder, ignoreSubmodules: follow.ignoreSubmodules)
  }
}

extension View {
  /// Keeps the folder data of a status line or a status bar current: the
  /// model follows the working folder of `session` while `definition`
  /// shows a module that needs it, and reads the folder again at the end
  /// of each turn.
  ///
  /// - Parameters:
  ///   - session: The session.
  ///   - model: The folder data of the view.
  ///   - definition: The definition that the view shows.
  /// - Returns: The view that keeps `model` current.
  func followsStatusLineFolder(
    of session: SessionModel, model: StatusLineModel, definition: StatusLineDefinition
  ) -> some View {
    modifier(StatusLineFolderFollow(session: session, model: model, definition: definition))
  }
}

extension EnvironmentValues {
  /// The folder watcher of the host for the status line and the status
  /// bar, or `nil` when the host gave none.
  ///
  /// The default is `nil`: no watch. The kit makes no ``FolderWatcher`` of
  /// its own. A status line that follows a folder with no watcher reads the
  /// folder only at the end of each turn, and the process logs one warning
  /// (``StatusLineWatcherWarning``).
  ///
  /// A change of the value to `nil` does not stop the watch of a line: the
  /// model of the line keeps the watcher that it has. A change to a
  /// different watcher moves the watch of the line to that watcher.
  @Entry public var statusLineFolderWatcher: FolderWatcher? = nil
}

extension View {
  /// Gives the folder watcher of the host to each status line and status
  /// bar in the view, so that one FSEvents stream watches the folders of
  /// all the packages of the host.
  ///
  /// A watched status line needs this modifier. The host makes one
  /// ``FolderWatcher`` for the process and gives it here and to each other
  /// package. With no watcher, the line reads the folder only at the end of
  /// each turn.
  ///
  /// The environment of SwiftUI does not go from one scene to a different
  /// scene. Thus put this modifier on the content of each scene that shows
  /// a status line or a status bar: each `WindowGroup`, `Window` and
  /// `Settings` scene, with the same watcher.
  ///
  /// This modifier also replaces the watcher of a ``StatusLineModel`` that
  /// the host made with a watcher and gave to a view. It does not give a
  /// watcher to a model that the host made with no watcher.
  ///
  /// - Parameter watcher: The watcher of the host.
  /// - Returns: The view with the watcher.
  public func statusLineFolderWatcher(_ watcher: FolderWatcher) -> some View {
    environment(\.statusLineFolderWatcher, watcher)
  }
}
