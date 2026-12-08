import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorCommandsUI
import SwiftUI

/// The zero-size view that keeps the target of a scope current and the
/// commands of the scope registered at its path.
///
/// SwiftUI calls `updateNSView` after each change to the values, so the
/// target always has the current values, system and path. The coordinator
/// is the `AgentScopeMount` (`AgentViewKitStyle`) that registers the commands at the path, so
/// the newest anchor of a path registers, and the teardown of an older
/// anchor does not remove the commands of a newer anchor.
///
/// A scope gives only its own steps: what it writes to its target, and what
/// it registers at its path. The attachment scope (``AgentAttachmentMount``)
/// and the side card scope (``SideCardMount``) use this view.
struct AgentScopeAnchor<Target: AnyObject>: NSViewRepresentable {
  /// The target to keep current.
  let target: Target

  /// The system to register in.
  let system: CommandSystem

  /// The path of the scope.
  let path: FocusPath

  /// Removes what ``register`` wrote at a path.
  let unregister: AgentScopeMount.Unregister

  /// Writes the current values to the target. The second argument is the
  /// view of the anchor, for a presenter that shows at the anchor.
  let write: @MainActor (Target, NSView) -> Void

  /// Registers the commands of the target at the path of the scope.
  let register: @MainActor (Target, FocusPath, inout CommandRegistry) -> Void

  /// Makes the scope mount that holds the path of this anchor.
  func makeCoordinator() -> AgentScopeMount {
    AgentScopeMount(unregister: unregister)
  }

  /// Makes the view of the anchor, writes the values and registers.
  func makeNSView(context: Context) -> NSView {
    let anchor = NSView(frame: .zero)
    apply(anchor: anchor, scopeMount: context.coordinator)
    return anchor
  }

  /// Writes the values and registers again. While a newer anchor holds the
  /// path, the registration waits until the path comes back to this anchor.
  func updateNSView(_ anchor: NSView, context: Context) {
    apply(anchor: anchor, scopeMount: context.coordinator)
  }

  /// Ends the registration of the anchor.
  static func dismantleNSView(_ anchor: NSView, coordinator: AgentScopeMount) {
    coordinator.unmount()
  }

  /// Writes the values to the target, and registers the commands at the
  /// current path.
  ///
  /// A change of the path or of the system ends the registration at the old
  /// place first.
  ///
  /// - Parameters:
  ///   - anchor: The view of the anchor.
  ///   - scopeMount: The coordinator, which holds the path.
  private func apply(anchor: NSView, scopeMount: AgentScopeMount) {
    write(target, anchor)
    scopeMount.mount(at: path, in: system) { [target, path, register] registry in
      register(target, path, &registry)
    }
  }
}
