import SwiftUI

/// Whose context menu a path chip (``AgentPathChip``) shows on its surface.
///
/// The placement of a chip tells it. A chip that stands alone, such as a value
/// of the inspector, a token of the composer, or a location of a tool call,
/// shows the file menu of the kit: Open, Reveal in Finder, Quick Look, Share,
/// Save, Copy. A chip inside a row, a tab or a header that has a context menu
/// of its own gives the surface to that menu, so a right-click anywhere on the
/// row shows the menu of the row, the chip included (the Mac convention). The
/// commands, the drag and the focus of the chip stay in both cases.
///
/// A container sets the value for its whole content with
/// ``SwiftUICore/View/pathChipContextMenu(_:)``. The host sets it on its own
/// tab or row when the chip lives in a view the kit does not own.
public enum PathChipContextMenu: Hashable, Sendable {
  /// The chip shows the file menu on its own surface. The default.
  case own

  /// The container of the chip has a context menu, and it holds on the whole
  /// surface, the chip included. The chip attaches no menu.
  case container
}

extension EnvironmentValues {
  /// Whose context menu a path chip shows (``PathChipContextMenu``).
  @Entry public var pathChipContextMenu: PathChipContextMenu = .own
}

extension View {
  /// Tells the path chips inside this view whose context menu they show.
  ///
  /// Set ``PathChipContextMenu/container`` on a row, a tab or a header that has
  /// its own context menu, so that menu wins on the whole surface, over the
  /// chips inside. A chip that stands alone keeps ``PathChipContextMenu/own``.
  ///
  /// - Parameter menu: Whose menu the chips inside show.
  /// - Returns: This view, with the value in the environment of its content.
  public func pathChipContextMenu(_ menu: PathChipContextMenu) -> some View {
    environment(\.pathChipContextMenu, menu)
  }
}
