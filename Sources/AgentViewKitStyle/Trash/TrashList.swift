import AppKit
import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The Trash of one view of the caller: the items that the user moved to the
/// Trash, newest first, with Put Back, Empty Trash and Delete Immediately.
///
/// The session list of AgentViewKit, the boards of KanbanViewKit and each
/// list of TestudoApp (sessions, skills, agents, rules, tools, marketplaces)
/// show one Trash each. The store of the caller keeps the items, the
/// selection and the pages. The list keeps none of them. The list gives the
/// selection back as the ids of the items (`selection`). It calls the
/// closures of the caller (``TrashListActions``) with the ids in list order.
///
/// ```swift
/// TrashList(items: store.trash, selection: $store.trashSelection, hasMore: store.trashHasMore,
///   actions: TrashListActions(
///     putBack: { try await store.putBack($0) }, emptyTrash: { try await store.emptyTrash() },
///     deleteImmediately: { try await store.erase($0) }, loadMore: { try await store.loadMoreTrash() },
///     onError: { store.show($0) }))
///   .commandScope(segment: FocusSegment(kind: "sessionTrash"))
/// ```
///
/// Commands: the list registers Put Back (Command-Delete), Empty Trash…
/// (Shift-Command-Delete) and Delete Immediately… (Option-Command-Delete) at
/// the command scope path of its caller (``TrashCommandVerb``). The deepest
/// scope wins. So Command-Delete is Put Back in the Trash and Move to Trash
/// in the list of the caller (``TrashCommands``). Put Back and Delete
/// Immediately need a selection. Empty Trash needs an item. While a text
/// input edits, no command runs, so each key keeps its text meaning.
///
/// Keys: the list routes no key itself. The key router of the window
/// (EditorKit's `.commandKeyRouting()`, which the host installs) runs each
/// key at the focused path. A list with no command system around it uses a
/// system of its own, which no router of the window knows. That list gets
/// no key, and its commands run only from its context menu.
///
/// Alerts: Empty Trash and Delete Immediately show the alert of Finder
/// (``TrashConfirmation``). Cancel is the default button. Empty Trash with
/// the Option key down shows no alert. When a closure fails, the list gives
/// the error to `onError`. It shows no alert of its own.
///
/// Rows: each row shows the symbol, the title, the detail line and the
/// removal line of its item ("Moved to Trash yesterday by Alice",
/// ``TrashRemovalText``), on the shared selectable surface. The relative time
/// counts from the time of the window and changes each minute, or counts
/// from the date of ``SwiftUI/View/trashListReferenceDate(_:)``. A click
/// selects one row. A Command-click adds or removes a row. A Shift-click adds
/// a range. A focus move to a row that is not selected, such as a `nav.*`
/// move of the host, selects that row. Each row is a focusable command scope
/// (``TrashListScope``). It is one accessibility element, with the
/// identifier of its item and the selected trait. A right click shows the
/// context menu of the row. When the row is not selected, the click first
/// selects it.
///
/// Pages: while `hasMore` is true, the last row is a progress row. The list
/// calls `loadMore` when that row scrolls into view. The stack is not lazy:
/// it makes each row of the pages that the store gives, so a `nav.*` move
/// reaches each row.
///
/// With no item, the list shows the empty state of Finder: "Trash Is Empty".
/// The list scrolls itself, so give it a bounded height. It has no margin
/// around its rows. The layout that holds it gives one, such as
/// `.scrollContentMargins(\.tile.margin)`.
public struct TrashList<Item: TrashListItem>: View {
  /// The items, in any order.
  let items: [Item]

  /// The selection of the store.
  let selection: Binding<Set<String>>

  /// Whether the store has more items than `items`.
  let hasMore: Bool

  /// The closures of the caller.
  let actions: TrashListActions

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath
  @Environment(\.editorStyle) private var editorStyle

  /// The path of the leaf-most focused command scope of the window.
  @FocusedValue(\.commandPath) private var focusedPath

  /// The target of the commands of the list. The mount writes the values of
  /// the caller to it.
  @State private var target = TrashCommandTarget<Item>()

  /// The system that the list uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  /// Makes the Trash of one view of the caller.
  ///
  /// - Parameters:
  ///   - items: The items of the Trash, in any order. The list shows them
  ///     newest first.
  ///   - selection: The selection of the store: the ids of the selected
  ///     items.
  ///   - hasMore: Whether the store has more items than `items`. `false` by
  ///     default.
  ///   - actions: The closures of the caller.
  public init(
    items: [Item], selection: Binding<Set<String>>, hasMore: Bool = false, actions: TrashListActions
  ) {
    self.items = items
    self.selection = selection
    self.hasMore = hasMore
    self.actions = actions
  }

  public var body: some View {
    let system = ambientSystem ?? standaloneSystem
    let callerPath = parentPath ?? .root(TrashListLayout.standaloneSegment)
    content(callerPath: callerPath, system: system)
      .commandScope(segment: TrashListScope.listSegment)
      .background(
        TrashListMount(
          target: target,
          values: TrashListMount.Values(
            items: items, selection: selection, actions: actions, system: system, path: callerPath))
      )
      .onChange(of: focusedPath) { _, focused in selectRow(on: focused, under: callerPath) }
      .alert(
        target.pendingConfirmation?.title ?? "", isPresented: isShowingAlert,
        presenting: target.pendingConfirmation
      ) { confirmation in
        Button(TrashConfirmation.cancelTitle, role: .cancel) { target.cancelPending() }
          .keyboardShortcut(.defaultAction)
        Button(confirmation.confirmTitle, role: .destructive) { target.confirm(confirmation) }
      } message: { confirmation in
        Text(confirmation.message)
      }
      .modifier(TrashListStandaloneScope(isStandalone: parentPath == nil))
      .commandSystem(system)
  }

  /// The empty state, or the rows.
  ///
  /// - Parameters:
  ///   - callerPath: The path at which the list registers.
  ///   - system: The command system of the list.
  /// - Returns: The content.
  @ViewBuilder private func content(callerPath: FocusPath, system: CommandSystem) -> some View {
    if items.isEmpty && !hasMore {
      ThemedEmptyState(
        title: Text("Trash Is Empty", bundle: .module), systemImage: EditorSymbol.tool(.delete).systemImage,
        description: Text("The items that you move to the Trash show here.", bundle: .module)
      )
      .onChrome()
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier(TrashListScope.emptyIdentifier)
    } else {
      rows(callerPath: callerPath, system: system)
    }
  }

  /// The rows, newest first, and the progress row of the next page.
  ///
  /// - Parameters:
  ///   - callerPath: The path at which the list registers.
  ///   - system: The command system of the list.
  /// - Returns: The scrolling stack of rows.
  private func rows(callerPath: FocusPath, system: CommandSystem) -> some View {
    let selected = selection.wrappedValue
    return EditorScrollView {
      VStack(spacing: editorStyle.spacing.xs) {
        ForEach(items.newestFirst) { item in
          let rowPath = TrashListScope.rowPath(for: item.id, under: callerPath)
          TrashListRow(
            item: item, isSelected: selected.contains(item.id), isScopeFocused: focusedPath == rowPath,
            system: system,
            select: { modifiers in select(item.id, modifiers: modifiers, at: rowPath, system: system) })
        }
        if hasMore {
          ProgressView()
            .controlSize(.small)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier(TrashListScope.loadMoreIdentifier)
            .onScrollVisibilityChange { isVisible in
              guard isVisible else { return }
              Task { await target.loadMore() }
            }
        }
      }
    }
  }

  /// Whether the alert of the target shows. A dismiss with no button ends
  /// the alert as Cancel does.
  private var isShowingAlert: Binding<Bool> {
    Binding(
      get: { target.pendingConfirmation != nil },
      set: { isShowing in if !isShowing { target.cancelPending() } })
  }

  /// Changes the selection for a click on a row, and gives the focus to the
  /// row on a click with no modifier key.
  ///
  /// - Parameters:
  ///   - id: The id of the item of the row.
  ///   - modifiers: The modifier keys of the click.
  ///   - rowPath: The path of the scope of the row.
  ///   - system: The command system of the list.
  private func select(_ id: String, modifiers: EventModifiers, at rowPath: FocusPath, system: CommandSystem) {
    target.select(id, modifiers: modifiers)
    guard modifiers.isDisjoint(with: [.command, .shift]) else { return }
    _ = system.geometry.requestFocus(at: rowPath)
  }

  /// Selects the row that took the focus, when it is not selected yet. A
  /// focus move to a selected row keeps the selection, so a focus that
  /// comes back to the list keeps a selection of more than one row.
  ///
  /// - Parameters:
  ///   - focused: The focused path of the window, or `nil`.
  ///   - callerPath: The path at which the list registers.
  private func selectRow(on focused: FocusPath?, under callerPath: FocusPath) {
    guard let id = TrashListScope.rowID(on: focused, under: callerPath), !selection.wrappedValue.contains(id)
    else { return }
    target.select(id, modifiers: [])
  }
}

extension EnvironmentValues {
  /// The date that the removal lines of a ``TrashList`` count from, or `nil`
  /// for the time of the window, which changes each minute.
  @Entry var trashListReferenceDate: Date?
}

extension View {
  /// Makes the removal lines of each ``TrashList`` in this view count from
  /// `date`, such as a fixed date for a screenshot.
  ///
  /// - Parameter date: The date, or `nil` for the time of the window, which
  ///   changes each minute.
  /// - Returns: A view whose Trash lists count from `date`.
  public func trashListReferenceDate(_ date: Date?) -> some View {
    environment(\.trashListReferenceDate, date)
  }
}

/// Puts a list with no command scope around it in a scope of its own, so its
/// rows and its commands have a path.
struct TrashListStandaloneScope: ViewModifier {
  /// Whether the list has no command scope around it.
  let isStandalone: Bool

  func body(content: Content) -> some View {
    if isStandalone {
      content.commandScope(segment: TrashListLayout.standaloneSegment)
    } else {
      content
    }
  }
}

/// One row of a ``TrashList``: the symbol, the title, the detail line and the
/// removal line of an item, on the selectable surface, in the command scope
/// of the row.
///
/// The row is focusable for activation only, as the rows of an
/// `AgentRowList` that opens on a click are, so a `nav.*` move and a jump
/// focus the row itself. The press of a click takes no first responder: a
/// press that did would move the focus on a Command-click, and the
/// selection, which follows a focus move, would then lose the other rows. A
/// click selects the row and gives it the focus. A
/// Command-click and a Shift-click run the commands of the list
/// (``TrashClickCommand``), which EditorKit takes in the window before the
/// row sees the click. The system focus effect is off
/// around the focusable view, and the selectable surface shows the focus as
/// a fill.
struct TrashListRow<Item: TrashListItem>: View {
  /// The item of the row.
  let item: Item

  /// Whether the item is selected.
  let isSelected: Bool

  /// Whether the scope of the row is the focused scope of the window.
  let isScopeFocused: Bool

  /// The command system of the list, whose commands the context menu shows.
  let system: CommandSystem

  /// Changes the selection for a click with the modifier keys: a click
  /// with no key, the accessibility action of the row, and the open of its
  /// context menu.
  let select: (EventModifiers) -> Void

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.trashListReferenceDate) private var referenceDate

  /// Whether the focusable view of the row holds the keyboard focus itself.
  @FocusState private var isFocused: Bool

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: editorStyle.spacing.s) {
      EditorSymbolImage(item.symbol)
      VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
        Text(item.title)
          .lineLimit(1)
        if !item.detail.isEmpty {
          secondary(item.detail)
        }
        TimelineView(.everyMinute) { context in
          secondary(
            TrashRemovalText.line(
              removedAt: item.removedAt, removedBy: item.removedBy, relativeTo: referenceDate ?? context.date))
        }
        .help(TrashRemovalText.dateRemoved(item.removedAt))
      }
    }
    .padding(editorStyle.tile.padding)
    .frame(maxWidth: .infinity, alignment: .leading)
    .selectableSurface(isSelected, isFocused: isFocused || isScopeFocused, corners: .step(TrashListLayout.radius))
    .focusable(interactions: .activate)
    .onTapGesture { select([]) }
    .focusEffectDisabled()
    .focused($isFocused)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityIdentifier(item.accessibilityIdentifier)
    .accessibilityAction { select([]) }
    .commandClick(.command, command: TrashClickCommand<Item>.Click.toggle.id)
    .commandClick(.shift, command: TrashClickCommand<Item>.Click.extend.id)
    .commandContextMenu(system, willOpen: selectForMenu)
    .commandScope(segment: TrashListScope.rowSegment(for: item.id))
    .navScrollable(.vertical)
  }

  /// Selects the row before its context menu opens, when it is not
  /// selected, as Finder does.
  private func selectForMenu() {
    guard !isSelected else { return }
    select([])
  }

  /// A secondary line of the row, in the caption font of the theme.
  ///
  /// - Parameter text: The text of the line.
  /// - Returns: The line.
  private func secondary(_ text: String) -> some View {
    Text(text)
      .lineLimit(1)
      .font(editorTheme.font(for: .ui, style: .caption))
      .foregroundStyle(.secondary)
  }
}

/// The fixed values of ``TrashList``. A generic view type cannot hold a
/// stored static property, so the values are in this separate type.
enum TrashListLayout {
  /// The radius step of the selectable surface of a row.
  static let radius = EditorStyle.Radius.small

  /// The segment of the scope of a list with no command scope around it.
  static let standaloneSegment = FocusSegment(kind: "trash")
}

/// The zero-size view that keeps the target of a ``TrashList`` current, and
/// its commands registered at the path of the caller.
///
/// SwiftUI calls `updateNSView` after each change of the values, so the
/// target has the current items, selection and closures. The mount registers
/// through an `AgentScopeMount`, so the newest mount of a path registers,
/// and the teardown of an older mount does not remove the commands of a
/// newer one.
struct TrashListMount<Item: TrashListItem>: NSViewRepresentable {
  /// The values of the list that the mount writes to its target.
  struct Values {
    /// The items, in any order.
    let items: [Item]
    /// The selection of the store.
    let selection: Binding<Set<String>>
    /// The closures of the caller.
    let actions: TrashListActions
    /// The system to register in.
    let system: CommandSystem
    /// The path at which the list registers.
    let path: FocusPath
  }

  /// The target to keep current.
  let target: TrashCommandTarget<Item>

  /// The values of the list.
  let values: Values

  func makeCoordinator() -> AgentScopeMount {
    AgentScopeMount { path, registry in
      TrashCommandTarget<Item>.unregister(at: path, from: &registry)
    }
  }

  func makeNSView(context: Context) -> NSView {
    let view = NSView(frame: .zero)
    target.firstResponder = { [weak view] in view?.window?.firstResponder }
    apply(to: context.coordinator)
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    apply(to: context.coordinator)
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: AgentScopeMount) {
    coordinator.unmount()
  }

  /// Writes the values to the target, and registers the commands of the
  /// list at its path.
  ///
  /// - Parameter scopeMount: The coordinator, which holds the path.
  private func apply(to scopeMount: AgentScopeMount) {
    target.items = values.items
    target.selection = values.selection
    target.actions = values.actions
    scopeMount.mount(at: values.path, in: values.system) { [target, path = values.path] registry in
      target.register(at: path, into: &registry)
    }
  }
}
