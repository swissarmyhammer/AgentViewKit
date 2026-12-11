import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACPClient
import SwiftUI

/// One MCP server in ``ConnectionsView`` (plan.md §12).
///
/// The row shows the `name` and the `transport` of an `MCPServerItem` of
/// the client model, and its `status` as EditorKit's `EditorStatusLabel`,
/// with the identifier ``statusIdentifier(for:)``. An
/// item with no `transport` has no transport text. The
/// row reads the item in its body. Thus a status change of the item shows in
/// this row with no other step.
public struct ConnectionRow: View {
  /// The start of the accessibility identifier of each row.
  public static let identifierPrefix = "connection-row-"

  /// The start of the accessibility identifier of the transport text of each
  /// row.
  public static let transportIdentifierPrefix = "connection-transport-"

  /// The start of the accessibility identifier of the status of each server,
  /// in a row and in a ``ToolCallView`` that waits for the server.
  public static let statusIdentifierPrefix = "connection-status-"

  /// The server to show, from `SessionModel.mcpServers`.
  let server: MCPServerItem

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary

  /// Makes a row.
  ///
  /// - Parameter server: The server to show, from `SessionModel.mcpServers`.
  public init(server: MCPServerItem) {
    self.server = server
  }

  /// The accessibility identifier of the row of a server.
  ///
  /// - Parameter name: The name of the server.
  /// - Returns: `connection-row-<name>`.
  public static func identifier(for name: String) -> String {
    AccessibilityIdentifier.make(prefix: identifierPrefix, value: name)
  }

  /// The accessibility identifier of the transport text in the row of a
  /// server.
  ///
  /// - Parameter name: The name of the server.
  /// - Returns: `connection-transport-<name>`.
  public static func transportIdentifier(for name: String) -> String {
    AccessibilityIdentifier.make(prefix: transportIdentifierPrefix, value: name)
  }

  /// The accessibility identifier of the status of a server.
  ///
  /// The reason of a failed status is not in the identifier.
  ///
  /// - Parameter status: The status of the server.
  /// - Returns: `connection-status-<status>`, such as
  ///   `connection-status-not-reported`.
  public static func statusIdentifier(for status: MCPServerStatus) -> String {
    AccessibilityIdentifier.make(prefix: statusIdentifierPrefix, value: statusIdentifierName(for: status))
  }

  /// The name of `status` in an accessibility identifier.
  ///
  /// - Parameter status: The status of the server.
  /// - Returns: The name, such as `not-reported`.
  private static func statusIdentifierName(for status: MCPServerStatus) -> String {
    switch status {
    case .notReported: "not-reported"
    case .connecting: "connecting"
    case .connected: "connected"
    case .failed: "failed"
    case .closed: "closed"
    }
  }

  public var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
        Text(server.name)
          .font(editorTheme.font(for: .ui, style: .headline))
          .lineLimit(1)
        if let transport = server.transport {
          Text(Self.label(for: transport))
            .font(editorTheme.font(for: .ui, style: .caption))
            .foregroundStyle(themeSecondary)
            .accessibilityIdentifier(Self.transportIdentifier(for: server.name))
        }
      }
      Spacer(minLength: editorStyle.spacing.s)
      StatusCaption(status: EditorStatus(server.status), identifier: Self.statusIdentifier(for: server.status))
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(server.name)
    .accessibilityIdentifier(Self.identifier(for: server.name))
  }

  /// The name of a transport that the user sees.
  ///
  /// - Parameter transport: The transport of the server.
  /// - Returns: The localized name from the String Catalog: "Local Process"
  ///   for a server that runs as a process on this Mac (`stdio`), or "HTTP"
  ///   for a server at a URL (`http`).
  static func label(for transport: MCPServerTransport) -> String {
    switch transport {
    case .stdio: String(localized: "Local Process", bundle: .module)
    case .http: String(localized: "HTTP", bundle: .module)
    }
  }
}

#Preview("MCP server rows") {
  AgentRowList(
    PreviewFixtures.mcpSession.mcpServers, id: \.name,
    scope: ConnectionsView.scope(for: PreviewFixtures.mcpSession)
  ) { server in
    ConnectionRow(server: server)
  }
  .scrollContentMargins(\.tile.margin)
}
