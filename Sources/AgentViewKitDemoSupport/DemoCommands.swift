import EditorCommands
import EditorCommandsUI
import SwiftUI

/// The commands of the ACP tab of the demo app (cards ^y9b0k3f and
/// ^rzf0y6k).
///
/// The tab adds two commands at its own scope (``tabSegment``), and its
/// toolbar buttons are the buttons of those commands:
///
/// | Command | Id | Key |
/// | --- | --- | --- |
/// | Stop Agent | `demo.stopAgent` | none |
/// | Settings… | `demo.showSettings` | Command-Comma |
///
/// The settings sheet has a key router and a scope of its own
/// (``settingsSheetSegment``), with one command, Close Settings
/// (`demo.closeSettings`). Return runs it as the default action of the
/// sheet, also in a field of the sheet; Esc and Command-W are its other
/// keys. The Done button of the sheet is the button of the command.
enum DemoCommands {
  /// The id of Stop Agent.
  static let stopAgentID: CommandID = "demo.stopAgent"

  /// The id of Settings….
  static let showSettingsID: CommandID = "demo.showSettings"

  /// The id of Close Settings.
  static let closeSettingsID: CommandID = "demo.closeSettings"

  /// The key of Settings…: Command-Comma, the key of the settings of a Mac
  /// app.
  nonisolated static let settingsKey: KeyChord = "⌘,"

  /// The key of Close Settings beside Return and Esc: Command-W, the key
  /// that closes a window.
  nonisolated static let closeKey: KeyChord = "⌘W"

  /// The owner of the commands that the ACP tab adds at its scope.
  static let owner = "AgentViewKitDemo"

  /// The segment of the scope of the ACP tab.
  static let tabSegment = FocusSegment(kind: "demoACPTab")

  /// The segment of the scope of the settings sheet.
  static let settingsSheetSegment = FocusSegment(kind: "demoSettingsSheet")

  /// The definition of Stop Agent, which runs `action`.
  ///
  /// - Parameter action: Stops the agent of the tab.
  /// - Returns: The definition.
  static func stopAgent(_ action: @escaping @MainActor () -> Void) -> CommandDefinition {
    definition(id: stopAgentID, title: "Stop Agent", icon: "stop.circle", action: action)
  }

  /// The definition of Settings…, which runs `action`.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the tab has a session whose settings show.
  ///   - action: Shows the settings sheet.
  /// - Returns: The definition, with the key Command-Comma.
  static func showSettings(
    isAvailable: @escaping @MainActor () -> Bool, _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    definition(
      id: showSettingsID, title: "Settings…", icon: "gearshape", key: settingsKey, isAvailable: isAvailable,
      action: action)
  }

  /// Registers Close Settings at `path`: the default action of the sheet
  /// (Return, also in a field), with Command-W, and with Esc.
  ///
  /// - Parameters:
  ///   - path: The path of the scope of the sheet.
  ///   - registry: The registry to register into.
  ///   - close: Closes the sheet.
  static func registerSettingsSheet(
    at path: FocusPath, into registry: inout CommandRegistry, close: @escaping @MainActor () -> Void
  ) {
    registry.bindDefaultAction(
      definition(id: closeSettingsID, title: "Close Settings", buttonTitle: "Done", key: closeKey, action: close),
      at: path,
      takesReturnInFields: true)
    // The default action binds Return alone, so the other keys of Close
    // Settings bind here.
    for key in [StandardChords.leave, closeKey] {
      registry.bindKey(key.asSequence, to: .command(closeSettingsID), mode: .cua, at: path, source: closeSettingsID)
    }
  }

  /// Removes what ``registerSettingsSheet(at:into:close:)`` wrote at `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope of the sheet.
  ///   - registry: The registry to remove the command from.
  static func unregisterSettingsSheet(at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unbindDefaultAction(closeSettingsID, at: path)
    registry.unregister(closeSettingsID, at: path)
  }

  /// A definition that runs `action`, through the closure command of
  /// EditorKit (`CommandDefinition.defaultAction(id:title:isActive:_:)`).
  ///
  /// - Parameters:
  ///   - id: The command id.
  ///   - title: The title of the menus, the palette and the button.
  ///   - buttonTitle: The caption of the button, or `nil` for the title.
  ///   - icon: The SF Symbol of the command, or `nil`.
  ///   - key: The CUA key of the command, or `nil`.
  ///   - isAvailable: Tells if the command can run now.
  ///   - action: Runs the command.
  /// - Returns: The definition.
  private static func definition(
    id: CommandID, title: String, buttonTitle: String? = nil, icon: String? = nil, key: KeyChord? = nil,
    isAvailable: @escaping @MainActor () -> Bool = { true }, action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    let command = CommandDefinition.defaultAction(id: id, title: title, isActive: isAvailable, action)
    return CommandDefinition(
      id: id, title: .static(title), buttonTitle: buttonTitle.map(CommandTitle.static), icon: icon, keys: key.map { [.cua: $0] } ?? [:], make: command.make)
  }
}

extension View {
  /// Puts this tab in the scope of the ACP tab, and adds Stop Agent and
  /// Settings… there while the agent runs.
  ///
  /// - Parameters:
  ///   - stopAgent: Stops the agent, or `nil` while no agent runs. With no
  ///     agent, the tab adds no command.
  ///   - canShowSettings: Tells if a session is selected, whose settings
  ///     the sheet shows.
  ///   - showSettings: Shows the settings sheet.
  /// - Returns: The tab in its scope.
  func acpTabCommands(
    stopAgent: (@MainActor () -> Void)?, canShowSettings: @escaping @MainActor () -> Bool,
    showSettings: @escaping @MainActor () -> Void
  ) -> some View {
    commandContribution(from: DemoCommands.owner) {
      guard let stopAgent else { return [] }
      return [
        DemoCommands.stopAgent(stopAgent),
        DemoCommands.showSettings(isAvailable: canShowSettings, showSettings),
      ]
    }
    .commandScope(segment: DemoCommands.tabSegment)
  }

  /// Puts this sheet content in the scope of the settings sheet, with a key
  /// router of its own, and binds Close Settings there
  /// (``DemoCommands/registerSettingsSheet(at:into:close:)``).
  ///
  /// - Parameter close: Closes the sheet.
  /// - Returns: The sheet content in its scope.
  func settingsSheetCommands(close: @escaping @MainActor () -> Void) -> some View {
    background { SettingsSheetCommandBinding(close: close) }
      .commandScope(segment: DemoCommands.settingsSheetSegment)
      .commandKeyRouting()
  }
}

/// A view with no size that binds Close Settings at the scope of the
/// settings sheet while it is on screen.
private struct SettingsSheetCommandBinding: View {
  /// Closes the sheet.
  let close: @MainActor () -> Void

  /// The system of the window, or `nil`.
  @Environment(\.commandSystem) private var system

  /// The path of the scope of the sheet, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  /// The mount of the binding. It is no observed state.
  @State private var mount = SettingsSheetCommandMount()

  var body: some View {
    let _ = mount.close = close
    Color.clear
      .frame(width: 0, height: 0)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .onAppear { attach() }
      .onChange(of: path) { attach() }
      .onDisappear { mount.detach() }
  }

  /// Attaches the mount at the path of the sheet, or detaches it with no
  /// system or no scope.
  private func attach() {
    guard let system, let path else {
      mount.detach()
      return
    }
    mount.attach(to: system, at: path)
  }
}

/// The one mount of the scope of the settings sheet.
@MainActor private final class SettingsSheetCommandMount {
  /// Closes the sheet: the block of the newest update of the view.
  var close: @MainActor () -> Void = {}

  /// The system and the path of the registration, or `nil` while detached.
  private var place: (system: CommandSystem, path: FocusPath)?

  /// Registers Close Settings at `path` in `system`.
  ///
  /// - Parameters:
  ///   - system: The system to register in.
  ///   - path: The path of the scope of the sheet.
  func attach(to system: CommandSystem, at path: FocusPath) {
    if let place, place.system !== system || place.path != path {
      detach()
    }
    place = (system, path)
    system.mount(at: path, by: self) { [weak self] registry in
      DemoCommands.registerSettingsSheet(at: path, into: &registry) { self?.close() }
    }
  }

  /// Removes the registration. A detached mount does nothing.
  func detach() {
    guard let place else { return }
    self.place = nil
    place.system.unmount(at: place.path, by: self) { registry in
      DemoCommands.unregisterSettingsSheet(at: place.path, from: &registry)
    }
  }
}
