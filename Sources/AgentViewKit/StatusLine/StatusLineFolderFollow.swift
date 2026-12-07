import FolderWatch
import FoundationModelsACPClient
import SwiftUI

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
private struct StatusLineFollow: Equatable {
  /// The folder to follow, or `nil` to follow no folder.
  let folder: String?

  /// Whether the git counts leave out the changes of submodules.
  let ignoreSubmodules: Bool

  /// The identity of the watcher of the host, or `nil` for the watcher of
  /// the model.
  let watcher: ObjectIdentifier?
}

/// Keeps the folder data of a status line or a status bar current (D194
/// (j)): the model follows the working folder of the session while the
/// definition shows a module that needs it, and reads the folder again at
/// the end of each turn.
private struct StatusLineFolderFollow: ViewModifier {
  /// The session.
  let session: SessionModel

  /// The folder data.
  let model: StatusLineModel

  /// The definition that the view shows.
  let definition: StatusLineDefinition

  /// The watcher of the host, or `nil` for the watcher of the model.
  @Environment(\.statusLineFolderWatcher) private var folderWatcher

  func body(content: Content) -> some View {
    let follow = StatusLineFollow(
      folder: definition.readsFolder ? StatusLineView.folder(of: session) : nil,
      ignoreSubmodules: definition.gitStatus.ignoreSubmodules,
      watcher: folderWatcher.map(ObjectIdentifier.init))
    content
      .task(id: follow) {
        if let folderWatcher {
          await model.use(folderWatcher)
        }
        await model.follow(follow.folder, ignoreSubmodules: follow.ignoreSubmodules)
      }
      .onChange(of: session.isRunning) { _, isRunning in
        // The end of each turn reads the folder again (D194 (j)).
        guard !isRunning else { return }
        Task { await model.refresh() }
      }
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
  /// bar, or `nil` for ``StatusLineModel/defaultFolderWatcher``.
  @Entry public var statusLineFolderWatcher: FolderWatcher? = nil
}

extension View {
  /// Gives the folder watcher of the host to each status line and status
  /// bar in the view, so that one FSEvents stream watches the folders of
  /// all the packages of the host.
  ///
  /// - Parameter watcher: The watcher of the host.
  /// - Returns: The view with the watcher.
  public func statusLineFolderWatcher(_ watcher: FolderWatcher) -> some View {
    environment(\.statusLineFolderWatcher, watcher)
  }
}
