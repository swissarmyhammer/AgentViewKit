import EditorCommands
import EditorCommandsUI
import EditorStyle
import SwiftUI

/// The focus scope of one control in a bar of a thread: Send, Stop, the
/// permission-mode picker, a sign-in button, a banner button, the composer
/// editor (KanbanViewKit D109 (e), "the jump is necessary").
///
/// The modifier adds the segment `agentControl:<identifier>` to the path of
/// the enclosing ``AgentCommandScope`` (``AgentScopeKind/control``). The scope
/// is a target of the EditorKit jump and navigation, as each EditorKit command
/// scope is: a jump session shows a label on the control, and the `nav.*`
/// commands of the host move to it. The scope gives no subject, and it adds
/// no context menu, so a command at its path acts on the thread.
///
/// The scope asks for the EditorKit leaf landing (`.targetable(true)`), and
/// EditorKit decides what a landed jump does. A landing on a button presses
/// it through its own accessibility press action, as a click does, so a
/// disabled button takes nothing, and a disabled control gets no jump label
/// and no nav stop. A landing on the segmented permission-mode picker only
/// focuses it: the arrow keys and Space then change its segment. A landing
/// on content that is no leaf control, such as the composer editor, focuses
/// the scope: a focusable view of the content, such as the text view of the
/// editor, or else the EditorKit beacon of the scope, and the scope then
/// draws its focus ring around the control, in the theme accent
/// (`\.themeAccent`), never in the `.tint` of a host (EditorKit ^d5f8cwa).
/// The ring has the corners of the control (``AgentControlCorners``): an
/// EditorKit button tells the scope the shape of its bezel, and
/// `.surfaceFocusRing(_:)` gives the ring the corners of a surface of the
/// kit. A `.focusEffectDisabled()` above the control turns the ring off. The
/// control itself shows no system focus effect
/// (`.withoutSystemFocusEffect()`, inside the scope), so the ring of the
/// scope is the one focus look of the control. The leaf landing also makes the accessibility hit test of the window
/// over the control answer the control, not a transcript row under the bar.
///
/// The beacon draws nothing and takes no click, and the scope draws nothing
/// but its focus ring, so the control keeps its look and its own background:
/// none. With no enclosing agent command
/// scope, the modifier does not change the view.
///
/// A view above the control can take the scope out of the EditorKit jump,
/// navigation and command targeting
/// (``SwiftUI/View/agentControlTargetable(_:)``), such as a control that
/// stays in the view tree while it is hidden. The scope then gets
/// `.targetable(.untargetable, asksForLeafLanding: true)`: a jump session
/// gives it no label, a commit on its path lands nowhere, and no nav move
/// stops on it. The scope keeps its request for the leaf landing in both
/// states, so the button in the scope takes no scope of its own, and a
/// change of the value does not change the view tree of the button. A
/// disabled control is not enough for a hidden control: EditorKit reads the
/// disabled state from the accessibility tree, and a hidden control is not
/// in that tree (task ^ts5hyjr).
///
/// A control that `yieldsToHostScope` takes its scope only while the
/// nearest enclosing scope is the agent command scope itself. A host that
/// puts the control in a command scope of its own, such as a scope around
/// the composer, makes that scope the jump target of the control: a landing
/// on it goes into the control, and does not stop at an inner scope.
struct AgentControlScope: ViewModifier {
  /// The segment of the control, such as `agentControl:prompt-submit`.
  let segment: FocusSegment

  /// The corners of the focus ring that the scope draws.
  let corners: AgentControlCorners

  /// Whether a command scope of the host around the control takes the
  /// place of the scope of the control.
  let yieldsToHostScope: Bool

  @Environment(\.agentCommandSystem) private var system
  @Environment(\.agentCommandScopeSegment) private var agentSegment
  @Environment(\.commandScopePath) private var enclosingPath
  @Environment(\.isAgentControlTargetable) private var isTargetable

  /// The EditorKit targeting of the scope: a target, or no target while a
  /// view above takes the control out of targeting.
  private var targeting: ScopeTargeting {
    isTargetable ? .targetable : .untargetable
  }

  /// Whether the control takes its own scope: in an agent command scope, and
  /// not in a scope of the host when the control yields to it.
  private var isScoped: Bool {
    guard system != nil else { return false }
    return !yieldsToHostScope || enclosingPath?.segments.last == agentSegment
  }

  func body(content: Content) -> some View {
    let control = content.withoutSystemFocusEffect()
    if isScoped {
      withRingCorners(
        control.commandScope(segment: segment).targetable(targeting, asksForLeafLanding: true))
    } else {
      control
    }
  }

  /// `scope` with the request for the corners of its ring, when the corners
  /// are the corners of a surface.
  ///
  /// - Parameter scope: The control in its scope.
  /// - Returns: The scope, with `.surfaceFocusRing(_:)` for the corners of a
  ///   surface, or with no request for the shape of the control.
  @ViewBuilder
  private func withRingCorners(_ scope: some View) -> some View {
    if let radius = corners.surfaceRadius {
      scope.surfaceFocusRing(radius)
    } else {
      scope
    }
  }
}

/// The corners of a bar control, which the focus ring of its scope
/// (``AgentControlScope``) follows.
enum AgentControlCorners: Equatable, Sendable {
  /// The shape that the control tells its scope: the bezel of an EditorKit
  /// button, such as the capsule of a floating glass action, the circle of a
  /// round button, or the continuous corners of a button of a bar. A control
  /// that tells no shape, such as the segmented permission-mode picker,
  /// takes a capsule, the EditorKit ring of a leaf control scope.
  case control

  /// The corners of a surface of the kit, in a step of the radius scale,
  /// such as the field of the composer around the editor.
  case surface(EditorStyle.Radius)

  /// The radius step of the surface that the ring of the scope follows, or
  /// `nil` for the shape of the control, so the scope asks for no corners.
  var surfaceRadius: EditorStyle.Radius? {
    switch self {
    case .control: nil
    case .surface(let radius): radius
    }
  }
}

extension EnvironmentValues {
  /// Whether the scope of a control of a bar of a thread
  /// (``AgentControlScope``) is a target of the EditorKit jump, navigation
  /// and commands. The default is `true`.
  @Entry var isAgentControlTargetable = true
}

extension View {
  /// Sets whether the scopes of the bar controls in this view are targets of
  /// the EditorKit jump, navigation and commands.
  ///
  /// Use it on a control that stays in the view tree while it is hidden,
  /// such as the scroll-to-bottom pill of a pinned list. Toggle it with a
  /// value, never with an `if` around the modifier, so the control keeps
  /// its identity and its state. Only the scope of the control reads the
  /// value, so a change of the value does not evaluate the body of the
  /// control.
  ///
  /// - Parameter isTargetable: Whether the scopes are targets.
  /// - Returns: The view with the targeting of its bar controls.
  func agentControlTargetable(_ isTargetable: Bool) -> some View {
    environment(\.isAgentControlTargetable, isTargetable)
  }

  /// Puts this control of a bar of a thread in its own focus scope, so that
  /// it is a target of the EditorKit jump and navigation.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the control, such as
  ///     `prompt-submit`. It is the id of the segment of the scope.
  ///   - corners: The corners of the control, which the focus ring of the
  ///     scope follows. The default is the shape that the control tells the
  ///     scope, such as the bezel of an EditorKit button.
  ///   - yieldsToHostScope: `true` to add no scope while a command scope of
  ///     the host, and not the agent command scope, encloses the control.
  /// - Returns: The control in its scope.
  func agentControlScope(
    _ identifier: String, corners: AgentControlCorners = .control, yieldsToHostScope: Bool = false
  ) -> some View {
    modifier(
      AgentControlScope(
        segment: AgentScopeKind.control(identifier), corners: corners, yieldsToHostScope: yieldsToHostScope))
  }
}
