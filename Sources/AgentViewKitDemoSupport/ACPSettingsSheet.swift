import AgentViewKit
import EditorInspector
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// The settings sheet of the ACP tab.
///
/// The sheet shows the ``ConnectionsView`` of the MCP servers of the session
/// model, the ``AgentInfoHeader`` and the ``AgentAuthView`` of the connection
/// model, and the ``ConfigOptionsView`` of the session model in the form
/// style. Each view reads the models directly.
///
/// The sheet has a key router and a scope of its own, with Close Settings
/// (`demo.closeSettings`, ``DemoCommands``): Return, Esc and Command-W run
/// it through the keymap, and the Done button is its button.
struct ACPSettingsSheet: View {
  /// The accessibility identifier of the Done button.
  static let doneIdentifier = "demo-settings-done"

  /// The minimum height of the connection list.
  static let connectionsHeight: CGFloat = 120

  /// The minimum width of the sheet.
  static let minimumWidth: CGFloat = 420

  /// The minimum height of the sheet.
  static let minimumHeight: CGFloat = 480

  /// The connection model of the agent.
  let connection: ConnectionModel

  /// The selected session model.
  let session: SessionModel

  /// Closes the sheet: the action of Close Settings.
  let close: @MainActor () -> Void

  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    NavigationStack {
      EditorScrollView {
        VStack(alignment: .leading, spacing: editorStyle.spacing.xl) {
          GroupBox("MCP Servers") {
            // The kit views have no margin of their own: the sheet spaces
            // them with the steps of the style.
            ConnectionsView()
              .environment(\.sessionModel, session)
              .scrollContentMargins(\.tile.margin)
              .frame(minHeight: Self.connectionsHeight)
          }
          GroupBox("Agent") {
            VStack(alignment: .leading) {
              AgentInfoHeader(connection: connection)
                .padding(.horizontal, editorStyle.spacing.m)
                .padding(.vertical, editorStyle.spacing.s)
              AgentAuthView(connection: connection)
            }
          }
          GroupBox("Session") {
            // The sheet scrolls, and the group box names the options, so
            // the inspector rows neither scroll nor show a header.
            ConfigOptionsView(session: session, style: .form)
              .inspectorScrolling(.host)
              .inspectorBlockHeader(.hidden)
          }
        }
        .padding()
      }
      .navigationTitle("Settings")
      .toolbar {
        // A plain toolbar item: the placement of a confirmation action
        // would give Done the Return of the system, with no command.
        ToolbarItem {
          EditorButton(command: DemoCommands.closeSettingsID)
            .accessibilityIdentifier(Self.doneIdentifier)
        }
      }
    }
    .frame(minWidth: Self.minimumWidth, minHeight: Self.minimumHeight)
    // A sheet is chrome, so its secondary text keeps the vibrant style.
    .onChrome()
    .settingsSheetCommands(close: close)
  }
}
