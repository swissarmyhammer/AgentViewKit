import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import SwiftUI

/// The focus scope that registers the agent commands of a session model
/// (plan.md §4.1, §11 decision 14).
///
/// The scope registers one command for each ``AgentCommandVerb``, and the keys
/// of ``AgentKeymap``, in the ambient `CommandSystem` of EditorKit. The scope
/// adds the segment `agentThread:<sessionId>` to the focus path, and gives the
/// `SessionModel` as the live subject of that segment, so that a command reads
/// it with `@FromTarget(kind: AgentScopeKind.thread)`. When no ancestor
/// installs a system with `.commandSystem(_:)`, the scope uses a private
/// system, and installs it for the views in the scope. Thus the views in the
/// scope still run the commands, and the item scopes in it give their
/// subjects to that system.
///
/// The scope also registers one value command (``ConfigValueCommand``) for
/// each value of each select config option of the session. The body of the
/// scope reads `SessionModel.configOptions`, so a `config_option_update`
/// updates the scope, and the registration then adds the commands of new
/// values and removes the commands of values that the session no longer
/// reports. The style of the environment
/// (``SwiftUI/View/configValueCommandStyle(_:)``) gives their titles and
/// menu places.
///
/// The scope does not register the verbs of the groups that the host turns
/// off with ``SwiftUI/View/agentCommandGroups(off:)`` (see
/// ``AgentCommandGroup``). It registers ``AgentCommandVerb/forkFromHere``
/// only when the host gives its fork action with
/// ``SwiftUI/View/onForkFromHere(unavailableReason:_:)``. For a read-only
/// session (`SessionModel.isReadOnly`, TestudoApp D208 (i)), it registers no
/// verb of a group that changes the session
/// (``AgentCommandGroup/changesSession``). When the host gives its composer
/// to the read-only threads
/// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``), the scope reads
/// it from the environment, as the fork action, and registers the verbs of
/// the group ``AgentCommandGroup/compose`` (TestudoApp D212 and D108).
///
/// Each command reads its eligibility from the model directly: the
/// `agentState`, the `pendingPermissions` and the `transcript` of a
/// `SessionModel` (see ``AgentCommandTarget``). The views in the scope give the
/// parts that only they have: ``ConversationView`` in an ``AgentThreadView``
/// gives its scroll anchors, ``AgentThreadView`` gives its store of the
/// expanded items, its search hits and its unavailable state
/// (``SwiftUI/View/threadUnavailable(_:)``), and ``PromptInputView`` gives its
/// submit and its focus. The mount gives the first responder of its window,
/// so that the find verbs know when a text input has the focus.
///
/// The scope shows the save panel of ``AgentCommandVerb/exportMarkdown``
/// (``MarkdownExportPresentation``). The name of the agent in the export
/// comes from the connection model that the thread view gives, or from the
/// ``SwiftUI/EnvironmentValues/connectionModel`` environment value.
///
/// ``AgentThreadView`` applies a scope for its model. To put a composer in
/// the same scope, apply ``SwiftUI/View/agentCommandScope(session:)`` to a
/// view that holds both. A thread view in a scope for the same model adds its
/// parts to that scope and does not make a second scope.
struct AgentCommandScope: ViewModifier {
  /// The session model that the commands act on.
  let session: SessionModel

  /// The scroll anchors of the thread list, or `nil`.
  let anchors: ScrollAnchorManager?

  /// The calls that show another session, or `nil` outside a thread view.
  var navigation: AgentSessionNavigation?

  /// The connection model that the thread view gives, or `nil`. With no
  /// value, the scope reads the connection model of the environment.
  var connection: ConnectionModel?

  /// The search hits of the thread view, or `nil` outside a thread view.
  var search: TranscriptSearch?

  /// Whether the thread view shows the unavailable message of the host in
  /// place of the transcript, or `nil` outside a thread view.
  var isUnavailable: Bool?

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.connectionModel) private var hostConnection
  @Environment(\.commandScopePath) private var parentPath
  @Environment(\.agentCommandTarget) private var enclosingTarget
  @Environment(\.agentCommandScopeSegment) private var enclosingSegment
  @Environment(\.pasteboard) private var pasteboard
  @Environment(\.expandedBlocksStore) private var expandedBlocks

  /// The report that the target gives to the requests that its commands
  /// start, or `nil`.
  @Environment(\.requestStartReport) private var reportRequestStart

  /// The groups of the commands that the host turns off.
  @Environment(\.agentCommandGroupsOff) private var groupsOff

  /// The style of the value commands of the session.
  @Environment(\.configValueCommandStyle) private var configValueStyle

  /// The fork action of the host, or `nil`.
  @Environment(\.forkFromHere) private var forkFromHere

  /// The composer of the host for the read-only threads, or `nil`
  /// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``).
  @Environment(\.threadComposerRoute) private var hostComposer

  /// The target of this scope.
  @State private var ownTarget = AgentCommandTarget()

  /// The system that the scope uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  func body(content: Content) -> some View {
    let segment = AgentCommandTarget.segment(for: session)
    if let enclosingTarget, enclosingSegment == segment {
      content.background(
        AgentCommandMount(
          target: enclosingTarget, scope: nil, anchors: anchors, expandedBlocks: expandedBlocks,
          navigation: navigation, connection: connection, search: search,
          isUnavailable: isUnavailable)
      )
      // With no scope of its own, the view still is one accessibility
      // container, as the scope in the other branch is. A thread view keeps
      // its list and its two bars as the children of one SwiftUI container,
      // in the order of their layers. A hit test from another process
      // (VoiceOver with the pointer, Hover Text, Voice Control, XCUI) gets
      // the list from SwiftUI at a point of a bar, and EditorKit corrects
      // that answer to the element of the later layer there. It reads the
      // layers only from the children of a SwiftUI container, never from
      // those of a platform view. Without this container, in the detail
      // column of a `NavigationSplitView` the list and the bars were children
      // of the hosting view of the column, and the hit test at the composer
      // editor answered the empty state behind the bar (CI run 49537573597).
      .accessibilityElement(children: .contain)
    } else {
      let path = parentPath?.appending(segment) ?? .root(segment)
      let system = ambientSystem ?? standaloneSystem
      let scope = AgentCommandMount.Scope(
        system: system, path: path, session: session,
        pasteboard: pasteboard, requestStartReport: reportRequestStart, groupsOff: groupsOff,
        connection: connection ?? hostConnection, forkFromHere: forkFromHere,
        hostComposer: hostComposer,
        configValues: ConfigValueCommand.commands(for: session.configOptions ?? []),
        configValueStyle: configValueStyle)
      content
        .environment(\.agentCommandTarget, ownTarget)
        .environment(\.agentCommandScopeSegment, segment)
        .environment(\.agentCommandSystem, system)
        .background(
          AgentCommandMount(
            target: ownTarget, scope: scope, anchors: anchors, expandedBlocks: expandedBlocks,
            navigation: navigation, search: search, isUnavailable: isUnavailable))
        .modifier(MarkdownExportPresentation(presenter: ownTarget.markdownExports))
        .commandScope(segment: segment, subject: session)
        .commandSystem(system)
    }
  }
}

extension View {
  /// Registers the agent commands of a session model for this view and each
  /// view in it (plan.md §4.1, §11 decision 14).
  ///
  /// Each command reads the session model directly and calls its methods:
  /// cancel follows `agentState` and calls `cancel(meta:)`, approve and reject
  /// read `pendingPermissions` and call `selectPermission(_:option:)`, and
  /// copy and jump read `transcript`. Apply the scope to a view that holds an
  /// ``AgentThreadView`` and a ``PromptInputView``, so that the commands
  /// submit and focus the composer. See ``AgentCommandVerb`` and
  /// ``AgentKeymap``. To turn off groups of the commands, apply
  /// ``SwiftUI/View/agentCommandGroups(off:)`` outside this scope.
  ///
  /// - Parameter session: The session model that the commands act on.
  /// - Returns: A view in the scope of the commands.
  public func agentCommandScope(session: SessionModel) -> some View {
    modifier(AgentCommandScope(session: session, anchors: nil))
  }

  /// Registers the agent commands of a session model, with the scroll
  /// anchors of the thread list.
  ///
  /// - Parameters:
  ///   - session: The session model that the commands act on.
  ///   - anchors: The scroll anchors of the thread list.
  ///   - navigation: The calls that show another session, or `nil`.
  ///   - connection: The connection model of the agent, or `nil` for the
  ///     connection model of the environment.
  ///   - search: The search hits of the thread view, or `nil`.
  ///   - isUnavailable: Whether the thread view shows the unavailable
  ///     message of the host in place of the transcript, or `nil` outside a
  ///     thread view.
  /// - Returns: A view in the scope of the commands.
  func agentCommandScope(
    session: SessionModel, anchors: ScrollAnchorManager, navigation: AgentSessionNavigation? = nil,
    connection: ConnectionModel? = nil, search: TranscriptSearch? = nil, isUnavailable: Bool? = nil
  ) -> some View {
    modifier(
      AgentCommandScope(
        session: session, anchors: anchors, navigation: navigation, connection: connection,
        search: search, isUnavailable: isUnavailable))
  }
}

// MARK: - Registration

/// Registers and removes the agent commands of a scope in a registry.
///
/// The mount of a scope and the headless tests use the same calls.
enum AgentCommandRegistration {
  /// One definition of a scope and the group of its verb.
  struct GroupedDefinition {
    /// The group of the verb of the definition.
    let group: AgentCommandGroup
    /// The EditorKit definition of the verb.
    let definition: CommandDefinition
  }

  /// Registers the scope node and the definitions at `path`.
  ///
  /// The call writes only the `.host` part of the node, with `contribution`
  /// as its part of the context: an attachment scope gives the selected
  /// files there (``AgentAttachmentTarget/contributeSelection(to:)``). It
  /// does not register a definition of a group in `groupsOff`. It
  /// unregisters that definition, so `CommandRegistry.unregister` also
  /// removes each key of it. Thus a group that a later call turns off goes
  /// away, and a group that a later call turns on comes back. The thread
  /// scope and each attachment scope use this call. A definition with a
  /// standard role binds its key to the role
  /// (`CommandRegistry.registerWithKeys(_:at:)`), such as Command-Y of Quick
  /// Look, so the key runs the role walk.
  ///
  /// - Parameters:
  ///   - definitions: The definitions of the scope, each with its group.
  ///   - path: The path of the scope.
  ///   - registry: The registry to register into.
  ///   - groupsOff: The groups whose definitions the call does not register.
  ///   - contribution: The part of the context that the `.host` part of the
  ///     node writes, or `nil` for none.
  static func register(
    _ definitions: [GroupedDefinition], at path: FocusPath, into registry: inout CommandRegistry,
    groupsOff: Set<AgentCommandGroup>, contribution: (@Sendable (inout CommandContext) -> Void)? = nil
  ) {
    registry.tree = registry.tree.merging(contribution, by: .host, at: path)
    for entry in definitions {
      if groupsOff.contains(entry.group) {
        registry.unregister(entry.definition.id, at: path)
      } else {
        registry.registerWithKeys(entry.definition, at: path)
      }
    }
  }

  /// Binds `chords` to the command `id` in the `mode` layer at `path`, the
  /// keys of a command after the key of its definition.
  ///
  /// The source of each binding is `id`. Thus a second
  /// `CommandRegistry.register` of the command removes the binding first,
  /// and `CommandRegistry.unregister` removes it with the command. The call
  /// binds nothing when `group` is in `groupsOff`, so the chords resolve to
  /// nothing. The CUA layer also serves the Vim and the Emacs keymap, after
  /// their own layers. A chord with spaces, such as `g g`, binds as a
  /// sequence of chords.
  ///
  /// - Parameters:
  ///   - chords: The chords to bind.
  ///   - id: The command id.
  ///   - group: The group of the command, or `nil` for a command that no
  ///     group turns off.
  ///   - path: The path of the scope.
  ///   - registry: The registry to bind into.
  ///   - groupsOff: The groups whose commands get no chord.
  ///   - mode: The keymap mode of the layer. The default is the CUA layer.
  nonisolated static func bindSecondaryKeys(
    _ chords: [KeyChord], to id: CommandID, group: AgentCommandGroup?, at path: FocusPath,
    into registry: inout CommandRegistry, groupsOff: Set<AgentCommandGroup> = [], mode: KeymapMode = .cua
  ) {
    guard !(group.map(groupsOff.contains) ?? false) else { return }
    for chord in chords {
      registry.bindKey(
        KeySequence(canonical: chord.rawValue), to: .command(id), mode: mode, at: path, source: id)
    }
  }

  /// Binds the standard role `std.copy` at each scope of
  /// ``AgentKeymap/copyRoleVerbs`` to the copy verbs of that scope that
  /// `isBound` accepts, or removes the role there when it accepts none.
  ///
  /// - Parameters:
  ///   - target: The target that the commands act on.
  ///   - thread: The path of the thread scope.
  ///   - registry: The registry to bind into.
  ///   - isBound: Tells if a verb gets its role.
  static func bindCopyRoles(
    of target: AgentCommandTarget, at thread: FocusPath, into registry: inout CommandRegistry,
    isBound: (AgentCommandVerb) -> Bool
  ) {
    for scope in AgentKeymap.copyRoleVerbs.keys {
      let path = scope.path(inThreadAt: thread)
      if let binding = copyRoleBinding(at: scope, for: target, isBound: isBound) {
        registry.bind(.copy, to: binding, at: path)
      } else {
        registry.unbind(.copy, at: path)
      }
    }
  }

  /// The binding of the standard role `std.copy` at `scope`: Edit > Copy
  /// runs the copy verb of the focused item among the verbs of the scope
  /// that `isBound` accepts (``AgentCopyRole``).
  ///
  /// The binding offers the role (`ClaimPolicy.offers`), so a verb that is
  /// not available goes on to the scope around it. It holds `target`
  /// weakly, as a definition does.
  ///
  /// - Parameters:
  ///   - scope: The scope of the thread.
  ///   - target: The target that the commands act on.
  ///   - isBound: Tells if a verb gets its role. The default accepts each
  ///     verb.
  /// - Returns: The binding, or `nil` when the scope has no copy verb that
  ///   `isBound` accepts.
  static func copyRoleBinding(
    at scope: AgentKeyScope, for target: AgentCommandTarget, isBound: (AgentCommandVerb) -> Bool = { _ in true }
  ) -> RoleBinding? {
    let verbs = (AgentKeymap.copyRoleVerbs[scope] ?? []).filter(isBound)
    guard !verbs.isEmpty else { return nil }
    return RoleBinding(policy: .offers) { [weak target] payload in
      AgentCopyRole(verbs: verbs, target: target, payload: payload)
    }
  }

  /// Registers the scope node, the commands, and the keys of `target` at
  /// `path`.
  ///
  /// `CommandRegistry.register` binds the keys of each definition. A second
  /// call for the same path replaces the first registration. The call writes
  /// only the `.host` part of the node, with no contribution. It keeps the
  /// layer flag and the `.scope` part that `.commandScope` wrote at the same
  /// path, so the fold gives the current live subject of the scope.
  ///
  /// The call does not register a verb of a group in `groupsOff`, or a verb
  /// that the target does not register (``AgentCommandTarget/registers(_:)``).
  /// It unregisters that verb, so `CommandRegistry.unregister` also removes
  /// each key of the verb. Thus a group or a host action that a later call
  /// turns off goes away, and one that a later call turns on comes back.
  ///
  /// The call registers the verbs before the secondary keys of
  /// ``AgentKeymap``. Esc is the first chord of
  /// ``AgentCommandVerb/clearSearchHits`` and a secondary chord of Stop, so
  /// Esc offers Clear Search Hits before Stop. The navigation keys of a verb
  /// bind at the scope of its list in the thread (``AgentKeyScope``), and
  /// the copy verbs bind the role `std.copy`
  /// (``bindCopyRoles(of:at:into:isBound:)``). A verb that the call does not
  /// register gets no key and no role.
  ///
  /// The call also registers one command for each of `configValues`, in the
  /// group ``AgentCommandGroup/config``, with the titles and the menu places
  /// of `configValueStyle`, when the target registers them
  /// (``AgentCommandTarget/registersConfigValues``). It removes each value
  /// command at `path` that is not in `configValues`, so a value that the
  /// session no longer reports loses its command.
  ///
  /// - Parameters:
  ///   - target: The target that the commands act on.
  ///   - path: The path of the scope.
  ///   - registry: The registry to register into.
  ///   - groupsOff: The groups whose verbs the call does not register.
  ///   - configValues: The values of the select config options of the
  ///     session (``ConfigValueCommand/commands(for:)``).
  ///   - configValueStyle: The style of the value commands.
  static func register(
    _ target: AgentCommandTarget, at path: FocusPath, into registry: inout CommandRegistry,
    groupsOff: Set<AgentCommandGroup> = [], configValues: [ConfigValueCommand] = [],
    configValueStyle: ConfigValueCommandStyle = .standard
  ) {
    let verbs = AgentCommandVerb.allCases
    let verbDefinitions = verbs.filter(target.registers).map { verb in
      GroupedDefinition(group: verb.group, definition: AgentCommand.definition(of: verb, for: target))
    }
    let valueDefinitions = (target.registersConfigValues ? configValues : []).map { value in
      GroupedDefinition(
        group: .config, definition: SetConfigValueCommand.definition(of: value, style: configValueStyle, for: target))
    }
    let kept = Set(valueDefinitions.map(\.definition.id))
    for id in valueCommandIDs(at: path, in: registry) where !kept.contains(id) {
      registry.unregister(id, at: path)
    }
    register(verbDefinitions + valueDefinitions, at: path, into: &registry, groupsOff: groupsOff)
    for verb in verbs where !target.registers(verb) {
      registry.unregister(verb.id, at: path)
    }
    let isBound = { (verb: AgentCommandVerb) in target.registers(verb) && !groupsOff.contains(verb.group) }
    AgentKeymap.bindSecondaryKeys(into: &registry, at: path, isBound: isBound) { verb in
      AgentCommand.definition(of: verb, for: target)
    }
    bindCopyRoles(of: target, at: path, into: &registry, isBound: isBound)
  }

  /// The id of each value command (``ConfigValueCommand``) that `registry`
  /// holds at `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope.
  ///   - registry: The registry to read.
  /// - Returns: The command ids.
  static func valueCommandIDs(at path: FocusPath, in registry: CommandRegistry) -> [CommandID] {
    registry.definitions(at: path).map(\.id).filter(ConfigValueCommand.isValueCommandID)
  }

  /// Removes each verb and each value command at `path`, and the `.host`
  /// part of the scope node, which `register` wrote.
  ///
  /// `CommandRegistry.unregister` also removes each key of a verb, the
  /// secondary keys of ``AgentKeymap`` too. The call also removes the
  /// definitions and the keys at the list scopes of the thread, and the copy
  /// roles. Thus a surface that
  /// reads the whole registry lists no command of a scope whose last mount
  /// went away, and no definition or role keeps the target of that mount
  /// alive. The attachment scopes remove their verbs the same way.
  ///
  /// The `.scope` part and the layer flag that `.commandScope` wrote at the
  /// same path stay. When no other owner stays, the node goes.
  ///
  /// EditorKit runs this only for the mount that holds the path, so the
  /// teardown of an older mount does not remove the registration of a newer
  /// mount at the same path (see `AgentScopeMount` (`AgentViewKitStyle`)).
  ///
  /// - Parameters:
  ///   - path: The path of the scope.
  ///   - registry: The registry to remove the verbs and the part from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    AgentKeymap.removeListBindings(from: &registry, at: path)
    for scope in AgentKeymap.copyRoleVerbs.keys {
      registry.unbind(.copy, at: scope.path(inThreadAt: path))
    }
    deregister(
      AgentCommandVerb.allCases.map(\.id) + valueCommandIDs(at: path, in: registry), at: path, from: &registry)
  }

  /// Removes each command of `ids` at `path`, and the `.host` part of the
  /// scope node. The thread scope, each attachment scope and each side card
  /// scope end their registration with this call.
  ///
  /// - Parameters:
  ///   - ids: The command ids that the scope registered.
  ///   - path: The path of the scope.
  ///   - registry: The registry to remove the commands and the part from.
  static func deregister(
    _ ids: [CommandID], at path: FocusPath, from registry: inout CommandRegistry
  ) {
    for id in ids {
      registry.unregister(id, at: path)
    }
    registry.tree = registry.tree.removing(.host, at: path)
  }
}

/// The zero-size view that keeps a target current and its registration
/// live.
///
/// SwiftUI calls `updateNSView` after each change to the values, so the
/// target always has the current model and parts. The teardown removes the
/// parts that this mount gave.
///
/// SwiftUI can make a newer mount at the same path before it dismantles this
/// one, for example when it rebuilds a chat, and two windows that show one
/// session have the same path. The owned scope registers through the
/// `AgentScopeMount` (`AgentViewKitStyle`) of the coordinator. The newest mount of a path
/// registers, so the definitions at the path act on the target of the newer
/// mount, and the teardown of an older mount does not remove them. When the
/// newer mount goes away first, the path goes back to the older mount on the
/// next pass of the main run loop.
struct AgentCommandMount: NSViewRepresentable {
  /// The values of a scope that the mount owns.
  struct Scope {
    /// The system to register in.
    let system: CommandSystem
    /// The path of the scope.
    let path: FocusPath
    /// The session model of the scope.
    let session: SessionModel
    /// The pasteboard of the copy command.
    let pasteboard: any Pasteboard
    /// The report of the requests that the commands start, or `nil`.
    let requestStartReport: ObservationReport<String>?
    /// The groups of the commands that the scope does not register.
    let groupsOff: Set<AgentCommandGroup>
    /// The connection model of the agent, or `nil`.
    let connection: ConnectionModel?
    /// The fork action of the host, or `nil`.
    let forkFromHere: ForkFromHereAction?
    /// The composer of the host for the read-only threads, or `nil`.
    let hostComposer: ThreadComposerRoute?
    /// The values of the select config options of the session, one for
    /// each value command.
    let configValues: [ConfigValueCommand]
    /// The style of the value commands.
    let configValueStyle: ConfigValueCommandStyle
  }

  /// The target to keep current.
  let target: AgentCommandTarget

  /// The scope that the mount owns, or `nil` when the mount only adds parts
  /// to the scope of an ancestor.
  let scope: Scope?

  /// The scroll anchors to add, or `nil`.
  let anchors: ScrollAnchorManager?

  /// The store of the expanded items to add, or `nil`.
  let expandedBlocks: ExpandedBlocksStore?

  /// The calls that show another session, or `nil`.
  var navigation: AgentSessionNavigation?

  /// The connection model to add, or `nil`.
  var connection: ConnectionModel?

  /// The search hits to add, or `nil`.
  var search: TranscriptSearch?

  /// The unavailable state of the thread view to add, or `nil` outside a
  /// thread view.
  var isUnavailable: Bool?

  /// The values that the teardown needs.
  final class Coordinator {
    /// The target of the mount.
    let target: AgentCommandTarget
    /// The registration of the owned scope at its path.
    let scopeMount = AgentScopeMount(unregister: AgentCommandRegistration.deregister(at:from:))
    /// The scroll anchors that the mount added.
    weak var anchors: ScrollAnchorManager?
    /// The store that the mount added.
    weak var expandedBlocks: ExpandedBlocksStore?
    /// The session navigation that the mount gave to the target.
    var navigation: AgentSessionNavigation?
    /// The connection model that the mount added.
    weak var connection: ConnectionModel?
    /// The search hits that the mount added.
    weak var search: TranscriptSearch?
    /// Whether the mount gave the unavailable state of a thread view to the
    /// target.
    var gaveUnavailableState = false

    /// Makes a coordinator for `target`.
    ///
    /// - Parameter target: The target of the mount.
    init(target: AgentCommandTarget) {
      self.target = target
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(target: target)
  }

  /// Writes the values to the target, and registers the owned scope. The
  /// newest mount of a path registers. The target reads the first responder
  /// of the window of the view.
  func makeNSView(context: Context) -> NSView {
    let view = NSView(frame: .zero)
    target.firstResponder = { [weak view] in view?.window?.firstResponder }
    target.window = { [weak view] in view?.window }
    apply(to: context.coordinator)
    register(heldBy: context.coordinator)
    return view
  }

  /// Writes the values to the target, and registers the owned scope again.
  /// While a newer mount holds the path, the registration waits until the
  /// path comes back to this mount.
  func updateNSView(_ nsView: NSView, context: Context) {
    apply(to: context.coordinator)
    register(heldBy: context.coordinator)
  }

  /// Ends the registration of the owned scope, and removes the parts that
  /// this mount gave to its target.
  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    let target = coordinator.target
    coordinator.scopeMount.unmount()
    if let anchors = coordinator.anchors, target.anchors === anchors {
      target.anchors = nil
    }
    if let store = coordinator.expandedBlocks, target.expandedBlocks === store {
      target.expandedBlocks = nil
    }
    if let navigation = coordinator.navigation, target.navigation === navigation {
      target.navigation = nil
    }
    if let connection = coordinator.connection, target.connection === connection {
      target.connection = nil
    }
    if let search = coordinator.search, target.transcriptSearch === search {
      target.transcriptSearch = nil
    }
    if coordinator.gaveUnavailableState {
      target.isSessionUnavailable = false
    }
  }

  /// Registers the owned scope through the `AgentScopeMount` (`AgentViewKitStyle`) of
  /// `coordinator`. With no owned scope, the call does nothing.
  ///
  /// - Parameter coordinator: The coordinator of this mount, whose scope
  ///   mount holds the path.
  private func register(heldBy coordinator: Coordinator) {
    guard let scope else {
      return
    }
    coordinator.scopeMount.mount(at: scope.path, in: scope.system) {
      [target, path = scope.path, groupsOff = scope.groupsOff, configValues = scope.configValues,
      configValueStyle = scope.configValueStyle] registry in
      AgentCommandRegistration.register(
        target, at: path, into: &registry, groupsOff: groupsOff, configValues: configValues,
        configValueStyle: configValueStyle)
    }
  }

  /// Writes the values to the target. The values touch only the target of
  /// this mount.
  ///
  /// - Parameter coordinator: The coordinator that records the values for
  ///   the teardown.
  private func apply(to coordinator: Coordinator) {
    if let scope {
      target.session = scope.session
      target.pasteboard = scope.pasteboard
      target.requestStartReport = scope.requestStartReport
      target.system = scope.system
      target.path = scope.path
      target.connection = scope.connection
      target.forkFromHere = scope.forkFromHere
      target.hostComposer = scope.hostComposer
    }
    if let anchors {
      target.anchors = anchors
      coordinator.anchors = anchors
    }
    if let expandedBlocks {
      target.expandedBlocks = expandedBlocks
      coordinator.expandedBlocks = expandedBlocks
    }
    if let navigation {
      target.navigation = navigation
      coordinator.navigation = navigation
    }
    if let connection {
      target.connection = connection
      coordinator.connection = connection
    }
    if let search {
      target.transcriptSearch = search
      coordinator.search = search
    }
    if let isUnavailable {
      target.isSessionUnavailable = isUnavailable
      coordinator.gaveUnavailableState = true
    }
  }
}

// MARK: - Composer

/// The view behind the editor of a composer that gives the composer to the
/// agent commands, and registers the commands of the composer at the scope
/// of its editor (``ComposerCommandRegistration``).
///
/// The view is an EditorKit `GeometryProbeView` with the size of the editor.
/// ``AgentCommandVerb/focusComposer`` asks the probe to focus the view at its
/// center, which is the editor.
///
/// The probe reads the command system and the path of the nearest scope from
/// the environment: the scope of the editor. It registers the commands
/// through an `AgentScopeMount` (`AgentViewKitStyle`), so the newest probe of
/// a path registers, and the teardown of an older probe does not remove the
/// commands of a newer one. With no agent command scope, the probe also
/// keeps the own target of the composer current (``OwnScope``): the session
/// model, the command system, the path of the scope and the report of the
/// requests.
struct ComposerCommandProbe: NSViewRepresentable {
  /// The values of the own target of a composer that is in no agent command
  /// scope.
  struct OwnScope {
    /// The session model of the composer, or `nil`.
    let session: SessionModel?
    /// The report of the requests that the commands start, or `nil`.
    let requestStartReport: ObservationReport<String>?
  }

  /// The target of the commands of the composer.
  let target: AgentCommandTarget

  /// The values of the own target of the composer, or `nil` when the target
  /// is the target of an agent command scope.
  let ownScope: OwnScope?

  /// Tells if a submit sends the text now.
  let canSubmit: @MainActor () -> Bool

  /// Submits the text of the composer. Returns the run of the submit hook
  /// of the host, or `nil` when the submit ended before the call returned.
  let submit: @MainActor () -> Task<Void, Never>?

  /// Replaces the text of the composer with the argument.
  let load: @MainActor (String) -> Void

  /// Inserts the argument at the caret of the editor.
  let insert: @MainActor (String) -> Void

  /// The attachment list of the composer, for Attach Files… and Paste as
  /// Attachment.
  let attachments: ComposerAttachments

  /// The command system of the scope of the editor, or `nil`.
  @Environment(\.commandSystem) private var system

  /// The path of the scope of the editor, or `nil` above every scope.
  @Environment(\.commandScopePath) private var path

  /// The groups of the commands that the host turns off.
  @Environment(\.agentCommandGroupsOff) private var groupsOff

  /// The values that the teardown needs.
  final class Coordinator {
    /// The target that the probe registered in.
    var target: AgentCommandTarget

    /// The registration of the commands of the composer at the scope of the
    /// editor.
    let scopeMount = AgentScopeMount(unregister: ComposerCommandRegistration.deregister(at:from:))

    /// Makes a coordinator for `target`.
    ///
    /// - Parameter target: The target of the scope.
    init(target: AgentCommandTarget) {
      self.target = target
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(target: target)
  }

  func makeNSView(context: Context) -> GeometryProbeView {
    let probe = GeometryProbeView(frame: .zero)
    register(probe, coordinator: context.coordinator)
    return probe
  }

  func updateNSView(_ probe: GeometryProbeView, context: Context) {
    register(probe, coordinator: context.coordinator)
  }

  func sizeThatFits(
    _ proposal: ProposedViewSize, nsView: GeometryProbeView, context: Context
  ) -> CGSize? {
    proposal.replacingUnspecifiedDimensions(by: .zero)
  }

  static func dismantleNSView(_ probe: GeometryProbeView, coordinator: Coordinator) {
    coordinator.scopeMount.unmount()
    coordinator.target.removeComposer(owner: ObjectIdentifier(probe))
  }

  /// Registers the composer hook of `probe` in the target, and the commands
  /// of the composer at the scope of the editor.
  ///
  /// - Parameters:
  ///   - probe: The probe view.
  ///   - coordinator: The coordinator that records the target.
  private func register(_ probe: GeometryProbeView, coordinator: Coordinator) {
    if coordinator.target !== target {
      coordinator.target.removeComposer(owner: ObjectIdentifier(probe))
      coordinator.target = target
    }
    target.composer = AgentComposerHook(
      owner: ObjectIdentifier(probe), canSubmit: canSubmit, submit: submit, load: load,
      focus: { [weak probe] in probe?.requestFocus() ?? false }, insert: insert,
      isEditing: { [weak probe] in Self.editorHasFocus(behind: probe) },
      leave: { [weak probe, system, path] in Self.leave(from: probe, system: system, path: path) })
    guard let system, let path else {
      coordinator.scopeMount.unmount()
      return
    }
    if let ownScope {
      apply(ownScope, to: probe, at: path, in: system)
    }
    coordinator.scopeMount.mount(at: path, in: system) { [target, groupsOff, attachments] registry in
      ComposerCommandRegistration.register(
        target, at: path, into: &registry, groupsOff: groupsOff, attachments: attachments)
    }
  }

  /// Tells if the editor of the composer is the first responder of its
  /// window: an editable text view that is the first responder, whose
  /// visible center is in the probe, which has the size of the editor.
  ///
  /// A text input of another view, such as a field of a request card, is
  /// not in the probe, so Leave Composer does not take its focus.
  ///
  /// - Parameter probe: The probe behind the editor, or `nil` when it is
  ///   gone.
  /// - Returns: `true` while the editor has the focus.
  private static func editorHasFocus(behind probe: GeometryProbeView?) -> Bool {
    guard let probe, let window = probe.window, TextInputFocus.isEditing(window.firstResponder),
      let textView = window.firstResponder as? NSView
    else { return false }
    let visible = textView.convert(textView.visibleRect, to: nil)
    return probe.convert(probe.bounds, to: nil).contains(CGPoint(x: visible.midX, y: visible.midY))
  }

  /// Moves the focus out of the editor of the composer, the action of Leave
  /// Composer (``AgentCommandVerb/leaveComposer``). The draft stays.
  ///
  /// The drill-out of the window (`nav.drillOut`) runs at the scope of the
  /// editor when the window has it, so the focus goes to the enclosing
  /// scope. Else the window of the probe takes the first responder from the
  /// editor.
  ///
  /// - Parameters:
  ///   - probe: The probe behind the editor, or `nil` when it is gone.
  ///   - system: The command system of the scope of the editor, or `nil`.
  ///   - path: The path of the scope of the editor, or `nil`.
  /// - Returns: `true` when the focus moved.
  private static func leave(from probe: GeometryProbeView?, system: CommandSystem?, path: FocusPath?) -> Bool {
    if let system, let path, system.registry.perform(ComposerCommandRegistration.drillOutID, at: path) {
      return true
    }
    return probe?.window?.makeFirstResponder(nil) ?? false
  }

  /// Writes the values of the own scope of the composer to the target, so
  /// its commands act on the session model and run at the path of the
  /// scope.
  ///
  /// - Parameters:
  ///   - ownScope: The values of the own scope.
  ///   - probe: The probe, whose window gives the first responder.
  ///   - path: The path of the own scope.
  ///   - system: The command system of the own scope.
  private func apply(
    _ ownScope: OwnScope, to probe: GeometryProbeView, at path: FocusPath, in system: CommandSystem
  ) {
    target.session = ownScope.session
    target.requestStartReport = ownScope.requestStartReport
    target.firstResponder = { [weak probe] in probe?.window?.firstResponder }
    target.system = system
    target.path = path
  }
}
