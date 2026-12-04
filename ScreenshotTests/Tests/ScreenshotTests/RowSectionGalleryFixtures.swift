@testable import AgentViewKit
import EditorCommands
import SwiftUI

/// A list of sections for the review gallery (TestudoApp D212): a section
/// with no detail, and the section "Other Agents" with the progress of a read
/// in its header, at the normal width and at a narrow width.
///
/// At the normal width the detail stands after the title. At the narrow width
/// the title and the detail do not fit on one line, so the detail moves below
/// the title.
@MainActor
enum RowSectionGalleryFixtures {
  /// The scope of the list.
  static let scope = AgentRowListScope(
    list: FocusSegment(kind: "rowSectionGalleryList"), rowKind: "rowSectionGalleryRow")

  /// The sections of the list: a section with no detail above the section
  /// with the progress of a read.
  static let sections = [
    AgentRowSection(id: "recent", title: "Recent", items: ["Fix the build", "Explain the error"]),
    AgentRowSection(
      id: "other", title: "Other Agents", items: ["Review the diff", "Run the tests again"],
      detail: "Reading 1,240 of 4,427"),
  ]

  /// The list of the sections.
  static var gallery: some View {
    AgentRowList(sections: sections, id: \.self, scope: scope) { title in
      Text(title)
    }
  }

  /// The width of a narrow column, in points: too narrow for the title and
  /// the detail on one line.
  nonisolated static let narrowWidth: CGFloat = 180

  /// The height of each image, in points.
  nonisolated static let height: CGFloat = 240

  /// The size of the image at the normal width.
  nonisolated static let size = CGSize(width: SnapshotFixtures.narrowWidth, height: height)

  /// The size of the image at the narrow width.
  nonisolated static let narrowSize = CGSize(width: narrowWidth, height: height)
}

/// A list of mixed rows for the review gallery (Testudo A5 and B2): the section
/// "Servers" with two server rows, each followed by the rows of its tools, and
/// a last "New Server" row of its own kind. Each kind of row has its own
/// segment kind and its own look.
@MainActor
enum RowListMixedGalleryFixtures {
  /// One row of the list: a server, a tool of a server, or the row that adds
  /// a server.
  enum Row: Hashable {
    /// The row of the server with this name.
    case server(String)

    /// The row of the tool with this name, of the server with that name.
    case tool(server: String, name: String)

    /// The row that adds a server.
    case newServer

    /// The focus segment of the row: one segment kind for each kind of row.
    var segment: FocusSegment {
      switch self {
      case .server(let name): FocusSegment(kind: "server", id: name)
      case .tool(let server, let name): FocusSegment(kind: "tool", id: "\(server).\(name)")
      case .newServer: FocusSegment(kind: "newServer", id: "new")
      }
    }
  }

  /// The scope of the list, with no row kind.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "rowListMixedGalleryList"))

  /// The one section of the list: two servers with their tools, and the row
  /// that adds a server.
  static let sections = [
    AgentRowSection(
      id: "servers", title: "Servers",
      items: [
        Row.server("files"), .tool(server: "files", name: "read"), .tool(server: "files", name: "write"),
        .server("search"), .tool(server: "search", name: "query"), .newServer,
      ])
  ]

  /// The list of the mixed rows.
  static var gallery: some View {
    AgentRowList(sections: sections, segment: \.segment, scope: scope, density: .compact) { row in
      switch row {
      case .server(let name):
        Label(name, systemImage: "server.rack").fontWeight(.semibold)
      case .tool(_, let name):
        Label(name, systemImage: "wrench.and.screwdriver").padding(.leading)
      case .newServer:
        Label("New Server", systemImage: "plus").foregroundStyle(.secondary)
      }
    }
  }

  /// The size of the image.
  nonisolated static let size = CGSize(
    width: SnapshotFixtures.narrowWidth, height: RowSectionGalleryFixtures.height)
}
