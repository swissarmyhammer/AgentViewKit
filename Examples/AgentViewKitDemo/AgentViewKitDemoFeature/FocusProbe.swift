#if DEBUG
  import AppKit
  import EditorCommandsUI
  import SwiftUI

  /// A test seam of the demo: an accessibility element whose value tells which
  /// responder has the focus in the key window and which focused command path
  /// the window publishes, so that a UI test can read what the menu bar reads.
  ///
  /// The value is
  /// `"<first responder class> | registry: <path> | published: <path> | <last click>"`.
  /// The registry path is `GeometryRegistry.focusedPath(in:)`, sampled on the timer. The
  /// published path is what `@FocusedCommandPath` and the menus read.
  /// The last click is the chain of view classes that the last left click hit.
  /// The value refreshes on a short timer of the main run loop.
  struct FocusProbe: View {
    /// The accessibility identifier of the probe.
    static let identifier = "focus-probe"

    /// The seconds between two refreshes of the first responder and the click.
    private static let refreshInterval: TimeInterval = 0.1

    /// The focused command path that the window publishes.
    @FocusedCommandPath private var focusedPath

    /// The command system of the window.
    @Environment(\.commandSystem) private var system

    /// The path that the registry reads from the first responder of the key window.
    @State private var registryPath = "nil"

    /// The class of the first responder of the key window.
    @State private var responder = "none"

    /// The view classes that the last left click hit, from the leaf up.
    @State private var click = "none"

    var body: some View {
      Color.clear
        .frame(width: 2, height: 2)
        .accessibilityElement()
        .accessibilityIdentifier(Self.identifier)
        .accessibilityLabel("Focus probe")
        .accessibilityValue("\(responder) | registry: \(registryPath) | published: \(focusedPath.map(String.init(describing:)) ?? "nil") | \(click)")
        .task { await refresh() }
        .task { watchClicks() }
    }

    /// Reads the first responder of the key window on a timer.
    private func refresh() async {
      while !Task.isCancelled {
        let window = NSApp.keyWindow
        let first = window?.firstResponder
        registryPath = window.flatMap { system?.geometry.focusedPath(in: $0) }.map(String.init(describing:)) ?? "nil"
        responder = first.map { String(describing: type(of: $0)) } ?? "nil"
        try? await Task.sleep(for: .seconds(Self.refreshInterval))
      }
    }

    /// Records the chain of views under each left click.
    private func watchClicks() {
      NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
        // AppKit calls a local monitor on the main thread.
        nonisolated(unsafe) let mouseDown = event
        MainActor.assumeIsolated {
          guard let content = mouseDown.window?.contentView else { return }
          let point = content.superview?.convert(mouseDown.locationInWindow, from: nil) ?? mouseDown.locationInWindow
          var names: [String] = []
          var view = content.hitTest(point)
          while let current = view, names.count < 6 {
            names.append(String(describing: type(of: current)))
            view = current.superview
          }
          click = names.joined(separator: " < ")
        }
        return mouseDown
      }
    }
  }

  extension View {
    /// Adds the focus probe at the bottom corner of the view.
    func focusProbe() -> some View {
      overlay(alignment: .bottomTrailing) { FocusProbe() }
    }
  }
#else
  import SwiftUI

  extension View {
    /// The release build has no focus probe.
    func focusProbe() -> some View { self }
  }
#endif
