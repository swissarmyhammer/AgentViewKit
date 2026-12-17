import AppKit
import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import SwiftUI

/// The scope of an ``AgentRowList``: the segment of the list, and the segment
/// kind of its rows for a list whose rows are all of one kind.
///
/// The list adds its segment to the path of the enclosing command scope, and
/// each row adds its own segment to the path of the list. Give each list of
/// one window its own list segment, for example with the id of its model, so
/// that two lists do not share one path.
///
/// A list whose rows are all of one kind, such as a list of sessions, uses
/// ``init(list:rowKind:)``: the segment of each row is `<rowKind>:<id>`. A
/// list whose rows are of more than one kind, such as servers and their tools,
/// uses ``init(list:)``: the host gives the segment of each row, and the
/// scope has no row kind.
public struct AgentRowListScope: Hashable, Sendable {
  /// The segment of the list, such as `sessionList:<id>`.
  public let list: FocusSegment

  /// The segment kind of each row, such as `session`, or `nil` for a list
  /// whose rows are of more than one kind.
  public let rowKind: String?

  /// Makes the scope of a list whose rows are all of one kind.
  ///
  /// - Parameters:
  ///   - list: The segment of the list.
  ///   - rowKind: The segment kind of each row.
  public init(list: FocusSegment, rowKind: String) {
    self.list = list
    self.rowKind = rowKind
  }

  /// Makes the scope of a list whose rows are of more than one kind. The host
  /// gives the segment of each row to the list (the `segment:` inits of
  /// ``AgentRowList``).
  ///
  /// - Parameter list: The segment of the list.
  public init(list: FocusSegment) {
    self.list = list
    self.rowKind = nil
  }

  /// The segment of the row with `id`, in a list whose rows are all of one
  /// kind.
  ///
  /// Use only a scope with a row kind (``init(list:rowKind:)``). A scope with
  /// no row kind has no segment for an id, and stops the program.
  ///
  /// - Parameter id: The id of the row.
  /// - Returns: The segment `<rowKind>:<id>`.
  public func rowSegment(for id: String) -> FocusSegment {
    guard let rowKind else {
      preconditionFailure("The scope \(list) has no row kind. Give the segment of each row.")
    }
    return FocusSegment(kind: rowKind, id: id)
  }

  /// The fixed start of the accessibility identifier of each row.
  public static let rowIdentifierPrefix = "agent-row-"

  /// The accessibility identifier of the row with `id`, in a list whose rows
  /// are all of one kind: the element that holds the content of the row and
  /// has its Open or Select action.
  ///
  /// Use only a scope with a row kind (``init(list:rowKind:)``).
  ///
  /// - Parameter id: The id of the row.
  /// - Returns: `agent-row-<list>/<rowKind>:<id>`.
  public func rowIdentifier(for id: String) -> String {
    rowIdentifier(for: rowSegment(for: id))
  }

  /// The accessibility identifier of the row with `segment`: the element
  /// that holds the content of the row and has its Open or Select action.
  ///
  /// For a list whose rows are all of one kind, this is the same text as the
  /// identifier of the id of the row.
  ///
  /// - Parameter segment: The focus segment of the row.
  /// - Returns: `agent-row-<list>/<kind>:<id>`.
  public func rowIdentifier(for segment: FocusSegment) -> String {
    AccessibilityIdentifier.make(prefix: Self.rowIdentifierPrefix, value: "\(list)/\(segment)")
  }
}

/// What opens a row of an ``AgentRowList`` with the mouse. Return and Space
/// open the focused row under each trigger.
public enum AgentRowOpenTrigger: Hashable, Sendable {
  /// A click selects a row, and a double click opens it.
  case doubleClick

  /// One click anywhere on a row opens it, and does not select it. The row
  /// takes no focus from the click, so the focus ends where `onOpen` puts it,
  /// such as on the tab of the opened item. The clicks after the first of a
  /// double click do nothing. A click on a row of a list with no `onOpen`
  /// selects the row.
  case click
}

/// How tight the rows of an ``AgentRowList`` stand. Each space comes from
/// `\.editorStyle`, so a theme sets it.
public enum AgentRowDensity: Hashable, Sendable {
  /// A row is a tile: the tile padding of the style around the content, and
  /// the tile margin between two rows.
  case regular

  /// A row of a sidebar: the extra small step of the style above the content,
  /// below it and between two rows, and the small step at its sides.
  case compact

  /// The inset of the content of a row from the edges of its surface.
  ///
  /// A host uses this value to line up a view with the content of the rows,
  /// such as a breadcrumb above the list: the leading edge of the content of
  /// a row is the leading edge of the row plus `leading`.
  ///
  /// - Parameter style: The style of the list.
  /// - Returns: The insets of a row.
  public func rowInsets(in style: EditorStyle) -> EdgeInsets {
    switch self {
    case .regular:
      EdgeInsets(
        top: style.tile.padding, leading: style.tile.padding, bottom: style.tile.padding,
        trailing: style.tile.padding)
    case .compact:
      EdgeInsets(
        top: style.spacing.xs, leading: style.spacing.s, bottom: style.spacing.xs,
        trailing: style.spacing.s)
    }
  }

  /// The space between two rows.
  ///
  /// - Parameter style: The style of the list.
  /// - Returns: The space.
  func rowSpacing(in style: EditorStyle) -> CGFloat {
    switch self {
    case .regular: style.tile.margin
    case .compact: style.spacing.xs
    }
  }

  /// The inset of a section header from the edges of the list: the side insets
  /// of a row, so the header lines up with the content of the rows. The space
  /// above and below it is the row spacing of the list. A header that follows
  /// another section also has the large step of the style (`spacing.l`) above
  /// it, so it reads as the start of a new section and not as a part of the
  /// row above it (Testudo ^dq8av7j).
  ///
  /// - Parameters:
  ///   - style: The style of the list.
  ///   - followsASection: Whether a section stands above the header.
  /// - Returns: The insets of a header.
  func headerInsets(in style: EditorStyle, followsASection: Bool) -> EdgeInsets {
    let row = rowInsets(in: style)
    return EdgeInsets(
      top: followsASection ? style.spacing.l : 0, leading: row.leading, bottom: 0, trailing: row.trailing)
  }
}

/// A list of rows whose selection and keys come from the command scopes of
/// EditorKit, its `nav.*` commands and its jump mode (EditorKit ^7wt12an: no
/// SwiftUI `List`).
///
/// The rows stand in EditorKit's `EditorScrollStack` (a `LazyVStack` in an
/// `EditorScrollView`), which paints nothing, so the list is transparent. The
/// scroll view turns the system focus effect off for each view in it. Each
/// row is a command scope with the focus segment of its row, so a jump
/// session of the host labels it, and a jump to it selects it. The selected
/// row is the row whose scope is the focused scope of the window
/// (`@FocusedCommandPath`), or
/// the current row of the host (see below). It sits on the shared selectable
/// surface
/// (`.selectableSurface(_:isFocused:corners:)`), the one place where the list paints the
/// accent. A click selects a row, or opens it in a list that opens on a click
/// (``AgentRowOpenTrigger/click``). Each row has the tile padding of the style
/// (`editorStyle.tile.padding`), and the rows have the tile margin between
/// them; a compact list (``AgentRowDensity/compact``) has smaller steps of the
/// style. The list has no margin around its rows (^rgsq3k4): the layout that
/// holds it gives one, such as `.scrollContentMargins(\.tile.margin)`.
///
/// The list can hold sections (``AgentRowSection``), each with a header above
/// its rows, in the one lazy stack. A section with no items shows no header.
/// The rows of all the sections act as the rows of one flat list: a header is
/// no row, so the keys, the jump labels and the mouse pass it by, and VoiceOver
/// reads it as a heading. When the focus lands on the first row of a section,
/// the list scrolls the header of the section into view with the row.
///
/// A host marks the row of the open item with `current:`, the id of that row,
/// or its focus segment in a list of mixed rows (see below).
/// A list has one selection: the current row, when the host names one, takes
/// the selectable surface and the `.isSelected` trait in place of the focused
/// row, so VoiceOver hears it as selected and the host adds no trait. The focus
/// stays where it is, and a focused row elsewhere shows the stronger accent
/// fill of the focus, with no selected trait (EditorKit `style.md`,
/// "Selection and focus"). A row that is both shows the focus fill only.
/// Return
/// opens the focused row. An id or a segment that names no row marks no row.
/// With no `current:`, the selection follows the focus.
///
/// The rows of one list can be of more than one kind, such as the servers of
/// a host, the tools of each server, and a last row that adds a server. Each
/// row then has its own focus segment, which the host gives. Make the list in
/// three steps:
///
/// 1. Give an enum `Item` with one case for each kind of row, and a property
///    that gives the focus segment of each item. Each item of the list has its
///    own segment. Two items of different kinds can have the same id.
/// 2. Give a scope with no row kind (``AgentRowListScope/init(list:)``), and
///    give the segment of each item with `segment:`.
/// 3. Switch on the item in the `row:` builder.
///
/// ```swift
/// enum ServerListItem {
///   case server(Server), tool(Tool), newServer
///
///   var segment: FocusSegment {
///     switch self {
///     case .server(let server): FocusSegment(kind: "server", id: server.id)
///     case .tool(let tool): FocusSegment(kind: "tool", id: tool.id)
///     case .newServer: FocusSegment(kind: "newServer", id: "new")
///     }
///   }
/// }
///
/// AgentRowList(rows, segment: \.segment, scope: AgentRowListScope(list: listSegment)) { row in
///   switch row {
///   case .server(let server): ServerRow(server)
///   case .tool(let tool): ToolRow(tool)
///   case .newServer: Label("New Server", systemImage: "plus")
///   }
/// }
/// ```
///
/// The keys, the jump labels and the mouse act on the rows of all the kinds
/// in list order. `current:` takes the segment of the current row, so it marks
/// only the row of that kind. The identifier of each row element is
/// ``AgentRowListScope/rowIdentifier(for:)-(FocusSegment)`` of its segment.
///
/// ``wrappingRows(_:)`` wraps each whole row, with its insets, so that a context
/// menu of the host covers the area that a click covers.
///
/// The list registers the `nav.*` commands of EditorKit at its own scope: the
/// Down Arrow and the Up Arrow select the next row and the row before, and Esc
/// moves the focus out of the rows to the list, which clears the selection. A
/// move past the last row that the lazy stack made scrolls to the next row.
/// Return and Space open the focused row with `onOpen`, and the mouse opens a
/// row too (``AgentRowOpenTrigger``).
///
/// The list does not read keys itself. The host installs a command system
/// (`.commandSystem(_:)`) and the key router of EditorKit
/// (`.commandKeyRouting()`) at the root of the window. The router performs
/// each key at the focused scope, so a key on a row reaches the commands of
/// the list. While a text field is in edit, such as a rename field in a row,
/// the router gives Return, Esc, the arrow keys and the typed characters to
/// the field (`TextInputKeys` of EditorKit). The router gets only the keys
/// of the window that it is in. A list in a sheet, a popover or another
/// window thus needs a `.commandKeyRouting()` of its own on the content of
/// that sheet, popover or window.
///
/// When no ancestor installs a command system, the list uses one of its own.
/// That system holds the scopes and the commands of the list, so a click and
/// the accessibility action Select still select a row. No key router reads
/// it, so the keys of the list do nothing in such a host.
///
/// Each row is one accessibility element that contains the elements of its
/// content, so VoiceOver reads each row as the content tells. Give the row
/// element a name with ``rowAccessibilityLabel(_:)``: with no label, the name
/// of the row element is the text of its content, joined with commas. The row
/// element
/// has the identifier of its segment (``AgentRowListScope``) and the
/// accessibility action Open, which opens the row as Return does, or Select in
/// a list with no `onOpen`, which selects the row. VoiceOver lists it in the
/// Actions menu of the row; a control in the row, such as a delete button,
/// keeps only its own actions.
///
/// The list scrolls itself, so give it a bounded height: the content of a
/// sidebar column, or any frame with a height. Do not put it in a SwiftUI
/// `List` or in another `ScrollView`. A `List` makes one row of the whole list,
/// and that row and an outer scroll view give it no height to fill, so it takes
/// the height of all its rows and the lazy stack makes each one.
public struct AgentRowList<Item, Row: View, Footer: View>: View {
  /// The headers and the rows of the stack, in list order.
  let entries: [AgentRowListEntry<Item>]

  /// The scope of the list.
  let scope: AgentRowListScope

  /// What opens a row with the mouse.
  let openTrigger: AgentRowOpenTrigger

  /// How tight the rows of the list stand.
  let density: AgentRowDensity

  /// The focus segment of the row that the host marks as open, or `nil` for
  /// a list whose selection follows the focus.
  let current: FocusSegment?

  /// The action that opens an item, or `nil` for a list whose rows do not
  /// open.
  let onOpen: ((Item) -> Void)?

  /// The builder of the content of a row.
  let row: (Item) -> Row

  /// The view after the last row, such as a "Load More" button.
  let footer: Footer

  /// The wrapper of each whole row, or `nil` for bare rows
  /// (``wrappingRows(_:)``).
  var rowWrapper: ((AnyView, Item) -> AnyView)?

  /// The accessibility label of the element of each row, or `nil` for a row
  /// element whose label is the text of its content
  /// (``rowAccessibilityLabel(_:)``).
  var rowLabel: ((Item) -> Text)?

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath
  @Environment(\.editorStyle) private var editorStyle

  /// The target of the commands of the list.
  @State private var target = AgentRowListTarget()

  /// The system that the list uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  /// Makes a list of rows with a view after the last row.
  ///
  /// - Parameters:
  ///   - items: The items of the rows, in list order.
  ///   - id: The id of an item. Each item of the list has its own id.
  ///   - scope: The scope of the list, with a row kind.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The id of the row that the host marks as open, the id that
  ///     `id` gives its item, or `nil` for a list whose selection follows the
  ///     focus. See ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row.
  ///   - footer: The builder of the view after the last row.
  public init(
    _ items: [Item], id: KeyPath<Item, String>, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: String? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row, @ViewBuilder footer: () -> Footer
  ) {
    self.init(
      items, segment: Self.segment(of: id, in: scope), scope: scope, openOn: openTrigger,
      density: density, current: current.map(scope.rowSegment(for:)), onOpen: onOpen, row: row,
      footer: footer)
  }

  /// Makes a list of sections with a view after the last row.
  ///
  /// - Parameters:
  ///   - sections: The sections, in list order. A section with no items shows
  ///     no header.
  ///   - id: The id of an item. Each item of the list has its own id, across
  ///     the sections too.
  ///   - scope: The scope of the list, with a row kind.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The id of the row that the host marks as open, the id that
  ///     `id` gives its item, or `nil` for a list whose selection follows the
  ///     focus. See ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row.
  ///   - footer: The builder of the view after the last row.
  public init(
    sections: [AgentRowSection<Item>], id: KeyPath<Item, String>, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: String? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row, @ViewBuilder footer: () -> Footer
  ) {
    self.init(
      sections: sections, segment: Self.segment(of: id, in: scope), scope: scope,
      openOn: openTrigger, density: density, current: current.map(scope.rowSegment(for:)),
      onOpen: onOpen, row: row, footer: footer)
  }

  /// Makes a list of rows of one or more kinds, with a view after the last
  /// row. See ``AgentRowList`` for how to make a list of mixed rows.
  ///
  /// - Parameters:
  ///   - items: The items of the rows, in list order.
  ///   - segment: The focus segment of the row of an item. Each item of the
  ///     list has its own segment. Two items of different kinds can have the
  ///     same id.
  ///   - scope: The scope of the list. A scope with no row kind
  ///     (``AgentRowListScope/init(list:)``) suits a list of mixed rows.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The focus segment of the row that the host marks as open,
  ///     or `nil` for a list whose selection follows the focus. See
  ///     ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row. Switch on the kind of the
  ///     item here.
  ///   - footer: The builder of the view after the last row.
  public init(
    _ items: [Item], segment: @escaping (Item) -> FocusSegment, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: FocusSegment? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row, @ViewBuilder footer: () -> Footer
  ) {
    self.init(
      entries: AgentRowListEntry.rows(of: items, segment: segment), scope: scope,
      openTrigger: openTrigger, density: density, current: current, onOpen: onOpen, row: row,
      footer: footer())
  }

  /// Makes a list of sections of rows of one or more kinds, with a view
  /// after the last row. See ``AgentRowList`` for how to make a list of mixed
  /// rows.
  ///
  /// - Parameters:
  ///   - sections: The sections, in list order. A section with no items shows
  ///     no header.
  ///   - segment: The focus segment of the row of an item. Each item of the
  ///     list has its own segment, across the sections too. Two items of
  ///     different kinds can have the same id.
  ///   - scope: The scope of the list. A scope with no row kind
  ///     (``AgentRowListScope/init(list:)``) suits a list of mixed rows.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The focus segment of the row that the host marks as open,
  ///     or `nil` for a list whose selection follows the focus. See
  ///     ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row. Switch on the kind of the
  ///     item here.
  ///   - footer: The builder of the view after the last row.
  public init(
    sections: [AgentRowSection<Item>], segment: @escaping (Item) -> FocusSegment,
    scope: AgentRowListScope, openOn openTrigger: AgentRowOpenTrigger = .doubleClick,
    density: AgentRowDensity = .regular, current: FocusSegment? = nil,
    onOpen: ((Item) -> Void)? = nil, @ViewBuilder row: @escaping (Item) -> Row,
    @ViewBuilder footer: () -> Footer
  ) {
    self.init(
      entries: AgentRowListEntry.entries(of: sections, segment: segment), scope: scope,
      openTrigger: openTrigger, density: density, current: current, onOpen: onOpen, row: row,
      footer: footer())
  }

  /// The focus segment of the row of an item in a list whose rows are all of
  /// one kind: `<rowKind>:<id>` of the scope.
  ///
  /// - Parameters:
  ///   - id: The id of an item.
  ///   - scope: The scope of the list, with a row kind.
  /// - Returns: The segment of the row of an item.
  private static func segment(of id: KeyPath<Item, String>, in scope: AgentRowListScope)
    -> (Item) -> FocusSegment
  {
    { item in scope.rowSegment(for: item[keyPath: id]) }
  }

  /// Makes a list of `entries`, the one path of the flat and the sectioned
  /// list.
  ///
  /// - Parameters:
  ///   - entries: The headers and the rows, in list order.
  ///   - scope: The scope of the list.
  ///   - openTrigger: What opens a row with the mouse.
  ///   - density: How tight the rows stand.
  ///   - current: The focus segment of the row that the host marks as open,
  ///     or `nil`.
  ///   - onOpen: The action that opens an item, or `nil`.
  ///   - row: The builder of the content of a row.
  ///   - footer: The view after the last row.
  private init(
    entries: [AgentRowListEntry<Item>], scope: AgentRowListScope, openTrigger: AgentRowOpenTrigger,
    density: AgentRowDensity, current: FocusSegment?, onOpen: ((Item) -> Void)?,
    row: @escaping (Item) -> Row,
    footer: Footer
  ) {
    self.entries = entries
    self.scope = scope
    self.openTrigger = openTrigger
    self.density = density
    self.current = current
    self.onOpen = onOpen
    self.row = row
    self.footer = footer
  }

  public var body: some View {
    let system = ambientSystem ?? standaloneSystem
    let path = parentPath?.appending(scope.list) ?? .root(scope.list)
    AgentRowListFocusReader { focusedPath in
      listContent(system: system, path: path, focusedPath: focusedPath)
    }
    .commandScope(segment: scope.list)
    .surfaceFocusRing(AgentRowListLayout.radius)
    .commandSystem(system)
  }

  /// The scroll view of the rows, below the system of the list.
  ///
  /// - Parameters:
  ///   - system: The system that the list registers in.
  ///   - path: The path of the scope of the list.
  ///   - focusedPath: The focused path of the window, read below the system.
  /// - Returns: The rows and the footer.
  private func listContent(system: CommandSystem, path: FocusPath, focusedPath: FocusPath?)
    -> some View
  {
    ScrollViewReader { proxy in
      EditorScrollStack(spacing: density.rowSpacing(in: editorStyle)) {
        ForEach(entries) { entry in
          switch entry {
          case .header(let sectionID, let title, let detail):
            AgentRowSectionHeader(
              title: title, detail: detail,
              identifier: AgentRowSectionHeader.identifier(for: sectionID)
            )
            .padding(density.headerInsets(in: editorStyle, followsASection: entry.id != entries.first?.id))
          case .row(let segment, let item):
            rowView(for: item, segment: segment, in: path, system: system, focusedPath: focusedPath)
          }
        }
        footer
      }
      .background(
        AgentRowListMount(target: target, values: values(system: system, path: path, proxy: proxy))
      )
      .onChange(of: focusedPath) { previous, focused in
        showHeader(of: focused, movingFrom: previous, in: path, proxy: proxy)
      }
    }
  }

  /// The row of `item`, on the selectable surface while it is the selected row
  /// of the list.
  ///
  /// - Parameters:
  ///   - item: The item of the row.
  ///   - segment: The focus segment of the row.
  ///   - listPath: The path of the scope of the list.
  ///   - system: The system that the list registers in, whose geometry
  ///     gives the focus to the row on a click.
  ///   - focusedPath: The focused path of the window.
  /// - Returns: The row.
  private func rowView(
    for item: Item, segment: FocusSegment, in listPath: FocusPath, system: CommandSystem,
    focusedPath: FocusPath?
  ) -> some View {
    let rowPath = listPath.appending(segment)
    return AgentRowListRow(
      segment: segment, identifier: scope.rowIdentifier(for: segment),
      isSelected: isSelected(row: segment, at: rowPath, focusedPath: focusedPath),
      select: { _ = system.geometry.requestFocus(at: rowPath) }, open: opener(of: item),
      openTrigger: openTrigger, density: density, label: rowLabel?(item),
      wrapper: rowWrapper.map { wrap in { wrap($0, item) } },
      content: { row(item) }
    )
  }

  /// Tells if a row wears the selection: the current row of the host, or the
  /// focused row in a list with no current row.
  ///
  /// - Parameters:
  ///   - segment: The focus segment of the row.
  ///   - rowPath: The path of the scope of the row.
  ///   - focusedPath: The focused path of the window.
  /// - Returns: `true` for the one selected row of the list.
  private func isSelected(row segment: FocusSegment, at rowPath: FocusPath, focusedPath: FocusPath?)
    -> Bool
  {
    current.map { $0 == segment } ?? (focusedPath == rowPath)
  }

  /// Scrolls the header of a section into view when a move up lands on the
  /// first row of that section.
  ///
  /// A move up brings the row in at the top edge, so the header above it stays
  /// out of view, and a scroll to the header ends with the row below it. A move
  /// down brings the row in at the bottom edge with the header above it, so it
  /// needs no scroll of its own. Two scrolls of one update do not add up: the
  /// last one wins, so the move up scrolls only to the header.
  ///
  /// - Parameters:
  ///   - focused: The path of the focused scope of the window, or `nil`.
  ///   - previous: The path that held the focus before, or `nil`.
  ///   - listPath: The path of the scope of the list.
  ///   - proxy: The proxy of the scroll view of the list.
  private func showHeader(
    of focused: FocusPath?, movingFrom previous: FocusPath?, in listPath: FocusPath,
    proxy: ScrollViewProxy
  ) {
    guard let focused, let previous, listPath.isAncestor(of: focused),
      let row = target.rowSegment(on: focused), let previousRow = target.rowSegment(on: previous),
      let index = target.rowSegments.firstIndex(of: row),
      let previousIndex = target.rowSegments.firstIndex(of: previousRow), index < previousIndex,
      let header = AgentRowListEntry.headerID(above: row, in: entries)
    else { return }
    proxy.scrollTo(header)
  }

  /// The action that opens `item`, or `nil` for a list whose rows do not
  /// open.
  ///
  /// - Parameter item: The item of a row.
  /// - Returns: The action.
  private func opener(of item: Item) -> (() -> Void)? {
    onOpen.map { open in { open(item) } }
  }

  /// The values that the mount writes to the target of the list.
  ///
  /// - Parameters:
  ///   - system: The system that the list registers in.
  ///   - path: The path of the scope of the list.
  ///   - proxy: The proxy of the scroll view of the list.
  /// - Returns: The values.
  private func values(system: CommandSystem, path: FocusPath, proxy: ScrollViewProxy)
    -> AgentRowListMount.Values
  {
    let rows = entries.compactMap(\.row)
    let open = onOpen.map { open in
      { (segment: FocusSegment) in
        if let row = rows.first(where: { $0.segment == segment }) {
          open(row.item)
        }
      }
    }
    return AgentRowListMount.Values(
      system: system, path: path, rowSegments: rows.map(\.segment), open: open, opensOnClick: openTrigger == .click,
      proxy: proxy)
  }
}

extension AgentRowList where Footer == EmptyView {
  /// Makes a list of rows.
  ///
  /// - Parameters:
  ///   - items: The items of the rows, in list order.
  ///   - id: The id of an item. Each item of the list has its own id.
  ///   - scope: The scope of the list, with a row kind.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The id of the row that the host marks as open, the id that
  ///     `id` gives its item, or `nil` for a list whose selection follows the
  ///     focus. See ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row.
  public init(
    _ items: [Item], id: KeyPath<Item, String>, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: String? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row
  ) {
    self.init(
      items, id: id, scope: scope, openOn: openTrigger, density: density, current: current,
      onOpen: onOpen, row: row
    ) {
      EmptyView()
    }
  }

  /// Makes a list of sections.
  ///
  /// - Parameters:
  ///   - sections: The sections, in list order. A section with no items shows
  ///     no header.
  ///   - id: The id of an item. Each item of the list has its own id, across
  ///     the sections too.
  ///   - scope: The scope of the list, with a row kind.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The id of the row that the host marks as open, the id that
  ///     `id` gives its item, or `nil` for a list whose selection follows the
  ///     focus. See ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row.
  public init(
    sections: [AgentRowSection<Item>], id: KeyPath<Item, String>, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: String? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row
  ) {
    self.init(
      sections: sections, id: id, scope: scope, openOn: openTrigger, density: density,
      current: current,
      onOpen: onOpen, row: row
    ) {
      EmptyView()
    }
  }

  /// Makes a list of rows of one or more kinds. See ``AgentRowList`` for how
  /// to make a list of mixed rows.
  ///
  /// - Parameters:
  ///   - items: The items of the rows, in list order.
  ///   - segment: The focus segment of the row of an item. Each item of the
  ///     list has its own segment. Two items of different kinds can have the
  ///     same id.
  ///   - scope: The scope of the list. A scope with no row kind
  ///     (``AgentRowListScope/init(list:)``) suits a list of mixed rows.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The focus segment of the row that the host marks as open,
  ///     or `nil` for a list whose selection follows the focus. See
  ///     ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row. Switch on the kind of the
  ///     item here.
  public init(
    _ items: [Item], segment: @escaping (Item) -> FocusSegment, scope: AgentRowListScope,
    openOn openTrigger: AgentRowOpenTrigger = .doubleClick, density: AgentRowDensity = .regular,
    current: FocusSegment? = nil, onOpen: ((Item) -> Void)? = nil,
    @ViewBuilder row: @escaping (Item) -> Row
  ) {
    self.init(
      items, segment: segment, scope: scope, openOn: openTrigger, density: density,
      current: current, onOpen: onOpen, row: row
    ) {
      EmptyView()
    }
  }

  /// Makes a list of sections of rows of one or more kinds. See
  /// ``AgentRowList`` for how to make a list of mixed rows.
  ///
  /// - Parameters:
  ///   - sections: The sections, in list order. A section with no items shows
  ///     no header.
  ///   - segment: The focus segment of the row of an item. Each item of the
  ///     list has its own segment, across the sections too. Two items of
  ///     different kinds can have the same id.
  ///   - scope: The scope of the list. A scope with no row kind
  ///     (``AgentRowListScope/init(list:)``) suits a list of mixed rows.
  ///   - openTrigger: What opens a row with the mouse. A double click by
  ///     default.
  ///   - density: How tight the rows stand. The tile spaces of the style by
  ///     default.
  ///   - current: The focus segment of the row that the host marks as open,
  ///     or `nil` for a list whose selection follows the focus. See
  ///     ``AgentRowList`` for how it stands beside the focus.
  ///   - onOpen: The action that Return and the open trigger run on an item,
  ///     or `nil` for a list whose rows do not open.
  ///   - row: The builder of the content of a row. Switch on the kind of the
  ///     item here.
  public init(
    sections: [AgentRowSection<Item>], segment: @escaping (Item) -> FocusSegment,
    scope: AgentRowListScope, openOn openTrigger: AgentRowOpenTrigger = .doubleClick,
    density: AgentRowDensity = .regular, current: FocusSegment? = nil,
    onOpen: ((Item) -> Void)? = nil, @ViewBuilder row: @escaping (Item) -> Row
  ) {
    self.init(
      sections: sections, segment: segment, scope: scope, openOn: openTrigger, density: density,
      current: current, onOpen: onOpen, row: row
    ) {
      EmptyView()
    }
  }
}

extension AgentRowList {
  /// Wraps each whole row of the list, with its insets, for a modifier that
  /// must cover the row: above all a context menu.
  ///
  /// The `row` of the wrapper is the row with its insets on its selectable
  /// surface, so a modifier on it covers the area that a click covers. The
  /// wrapper stands inside the command scope of the row, so a modifier that
  /// reads `\.commandScopePath` reads the path of the row:
  ///
  /// ```swift
  /// AgentRowList(sessions, id: \.id, scope: scope) { session in
  ///   Text(session.title)
  /// }
  /// .wrappingRows { row, _ in row.itemContextMenu() }
  /// ```
  ///
  /// A context menu on the content that the `row:` builder of the list makes
  /// stops at the content, so a right click in an inset shows no menu.
  ///
  /// - Parameter wrapper: The builder of the wrapped row, from the whole row
  ///   and its item.
  /// - Returns: The list, with each row wrapped.
  public func wrappingRows<Wrapped: View>(
    @ViewBuilder _ wrapper: @escaping (_ row: AnyView, _ item: Item) -> Wrapped
  ) -> Self {
    var list = self
    list.rowWrapper = { row, item in AnyView(wrapper(row, item)) }
    return list
  }

  /// Gives the accessibility element of each row a label: the name that
  /// VoiceOver reads for the row, and the `label` of the row element in a UI
  /// test.
  ///
  /// The row element contains the elements of its content, so a label on
  /// the content, or in a wrapper of ``wrappingRows(_:)``, names the content
  /// and not the row. This label names the row element itself. With no label,
  /// the name of the row element is the text of its content, joined with
  /// commas:
  ///
  /// ```swift
  /// AgentRowList(sessions, id: \.id, scope: scope) { session in
  ///   SessionRow(session)
  /// }
  /// .rowAccessibilityLabel { session in Text(session.title) }
  /// ```
  ///
  /// - Parameter label: The label of the row of an item. Give localized
  ///   text.
  /// - Returns: The list, with a label on each row element.
  public func rowAccessibilityLabel(_ label: @escaping (_ item: Item) -> Text) -> Self {
    var list = self
    list.rowLabel = label
    return list
  }
}

/// The fixed values of ``AgentRowList``.
///
/// A generic view type cannot hold a stored static property, so the values
/// are in this separate type.
enum AgentRowListLayout {
  /// The radius step of the selectable surface of a row, and of the focus
  /// ring of the list, an area with no surface of its own.
  static let radius = EditorStyle.Radius.small
}

/// One row of an ``AgentRowList``: the content in the command scope of the
/// row, on the selectable surface while it is the selected row of the list.
///
/// The row is focusable, as the rows of the EditorKit TodoList example are,
/// so a `nav.*` move and a jump focus the row itself, and not a control in
/// it. The list, and not the `@FocusState` of the row, knows the selection:
/// it reads the focused path of the window and the current row of the host,
/// and passes `isSelected`. A click selects the row through the geometry of
/// the command system, as a `nav.*` move does; ``AgentRowClicks`` holds the
/// clicks, which depend on the open trigger of the list.
///
/// The focus lands on one of two views. A row that is focusable with each
/// interaction (``AgentRowOpenTrigger/doubleClick``) takes the first
/// responder itself, and the `@FocusState` of the row knows that focus. A row
/// that is focusable only for activation leaves the first responder to the
/// beacon of its scope. The selectable surface shows both as the stronger
/// accent fill, and the selection as the soft accent fill. The system focus
/// effect is off around the focusable view, so SwiftUI draws no focus ring,
/// and the scope of the row draws no focus ring (EditorKit style.md,
/// "Selection and focus").
struct AgentRowListRow<Content: View>: View {
  /// The segment of the scope of the row.
  let segment: FocusSegment

  /// The accessibility identifier of the row element
  /// (``AgentRowListScope/rowIdentifier(for:)-(FocusSegment)``).
  let identifier: String

  /// Whether this is the selected row of the list: the current row of the
  /// host, or the focused row in a list with no current row.
  let isSelected: Bool

  /// The action that gives the focus to the scope of the row.
  let select: () -> Void

  /// The action that opens the row, or `nil` for a row that does not open.
  let open: (() -> Void)?

  /// What opens the row with the mouse.
  let openTrigger: AgentRowOpenTrigger

  /// How tight the rows of the list stand.
  let density: AgentRowDensity

  /// The accessibility label of the row element, or `nil` for the text of
  /// the content of the row.
  let label: Text?

  /// The wrapper of the whole row, or `nil` for a bare row.
  let wrapper: ((AnyView) -> AnyView)?

  /// The content of the row.
  @ViewBuilder let content: Content

  @Environment(\.editorStyle) private var editorStyle

  /// Whether the focusable view of the row holds the keyboard focus itself.
  @FocusState private var isFocused: Bool

  var body: some View {
    wrappedSurface
      .modifier(
        AgentRowClicks(
          trigger: openTrigger, select: select, open: open, identifier: identifier, label: label)
      )
      .focusEffectDisabled()
      .focused($isFocused)
      .commandScope(segment: segment)
      .navScrollable(.vertical)
  }

  /// The content with its insets on the selectable surface, in the wrapper of
  /// the host. The shape of the surface reaches the wrapper, so a context menu
  /// of the host covers the area that a click covers.
  @ViewBuilder private var wrappedSurface: some View {
    let surface =
      content
      // A row has the context menu of the host on its whole surface (the
      // wrapper), so a path chip in it shows no menu of its own.
      .pathChipContextMenu(.container)
      .padding(density.rowInsets(in: editorStyle))
      .frame(maxWidth: .infinity, alignment: .leading)
      .selectableSurface(
        isSelected, isFocused: isFocused, corners: .step(AgentRowListLayout.radius))
    if let wrapper {
      wrapper(AnyView(surface))
    } else {
      surface
    }
  }
}

/// The clicks of one row of an ``AgentRowList``, by the open trigger of the
/// list, and the focusable view that a `nav.*` move and a jump focus.
///
/// Under ``AgentRowOpenTrigger/doubleClick``, a click selects the row and a
/// double click opens it. Under ``AgentRowOpenTrigger/click``, the row is
/// focusable only for activation (`FocusInteractions.activate`), because a
/// focusable view with every interaction takes the first responder on the
/// press of a click: the press of the second click of a double click would take
/// the focus back from the item that the first click opened. A `nav.*` move and
/// a jump still focus the row, through its scope. The activation interaction
/// does not open the row on Space: with no key router in the window, Space
/// opens nothing (`AgentRowListNoHostKeysHostedTests`). Space opens the row
/// only through the keymap (``AgentRowListOpenCommand``).
///
/// Under each trigger, the row is a container element with the identifier of
/// the row and the accessibility action ``openActionName``, which opens the row
/// as Return does, or ``selectActionName`` in a list with no `onOpen`, which
/// selects it. VoiceOver lists the action in the Actions menu of the row. The
/// action stands on the container, so the elements of the content, such as the
/// Move to Trash button of a session row, keep only their own actions.
struct AgentRowClicks: ViewModifier {
  /// What opens the row with the mouse.
  let trigger: AgentRowOpenTrigger

  /// The action that gives the focus to the scope of the row.
  let select: () -> Void

  /// The action that opens the row, or `nil` for a row that does not open.
  let open: (() -> Void)?

  /// The accessibility identifier of the row element.
  let identifier: String

  /// The accessibility label of the row element, or `nil` for the text of
  /// the content of the row.
  let label: Text?

  /// The name of the accessibility action of a row that opens.
  static var openActionName: String { String(localized: "Open", bundle: .module) }

  /// The name of the accessibility action of a row that does not open.
  static var selectActionName: String { String(localized: "Select", bundle: .module) }

  /// SwiftUI folds a container element whose one child is a container
  /// element into that child, and the identifier of the row would then take
  /// the place of the identifier of a content such as a `ConnectionRow`. A
  /// clear overlay that is hidden from accessibility, and takes no click, is a
  /// second child, so the row element stands a level above the content.
  func body(content: Content) -> some View {
    labeled(
      selectsOnClick(
        clicks(on: content)
          .overlay { Color.clear.accessibilityHidden(true).allowsHitTesting(false) }
          .accessibilityElement(children: .contain)
          .accessibilityIdentifier(identifier)),
      content: content
    )
    .accessibilityAction(
      named: Text(open == nil ? Self.selectActionName : Self.openActionName), activate)
  }

  /// `element` with the label of the row: ``label`` when the host gives one,
  /// or else the text of `content`.
  ///
  /// SwiftUI makes the fallback label from the text views of `content`, and
  /// joins them with commas. The elements of the content stay in the row
  /// element as they are. A label that the content sets on itself comes back
  /// one time for each text view in it, so the host names the row with
  /// ``AgentRowList/rowAccessibilityLabel(_:)``.
  ///
  /// - Parameters:
  ///   - element: The row element, which contains the elements of `content`.
  ///   - content: The row, from which the fallback label comes.
  /// - Returns: The row element, with its label.
  @ViewBuilder private func labeled(_ element: some View, content: Content) -> some View {
    if let label {
      element.accessibilityLabel(label)
    } else {
      element.accessibilityLabel { _ in content }
    }
  }

  /// `content` with the clicks of the trigger, each a click that runs the
  /// open command of the list (``AgentRowListOpenCommand``), the command that
  /// Return runs:
  ///
  /// - The double click of the keymap (`StandardChords.openClick`), through
  ///   EditorKit's `.commandClick`, under each trigger. Under
  ///   ``AgentRowOpenTrigger/click`` the first click of the double click
  ///   opened the row already, so the bound click runs
  ///   ``AgentRowListRepeatClickCommand``, which does nothing: the row does
  ///   not open again, and the second click does not take the focus back from
  ///   the item that the host opened.
  /// - Under ``AgentRowOpenTrigger/click``, a plain click on the row, not on a
  ///   control or a scope in it, focuses the scope of the row and runs its
  ///   default action, which is the open command. A row that does not open
  ///   has no available open command, so its click only focuses the row.
  ///
  /// - Parameter content: The row.
  /// - Returns: The row, with its clicks.
  @ViewBuilder private func clicks(on content: Content) -> some View {
    switch trigger {
    case .doubleClick:
      content
        .focusable()
        .commandClick(command: AgentRowListOpenCommand.commandID, accessibilityAction: .hidden)
    case .click:
      content
        .focusable(interactions: .activate)
        .runsDefaultActionOnClick()
        .defaultActionCommand(existing: AgentRowListOpenCommand.commandID)
        .commandClick(command: AgentRowListRepeatClickCommand.commandID, accessibilityAction: .hidden)
    }
  }

  /// The row element with the click that selects the row under
  /// ``AgentRowOpenTrigger/doubleClick``: EditorKit's
  /// `.focusesScopeOnClick()` gives the focus to the scope of the row on a
  /// plain click, beside the double click that opens it (a click of the
  /// keymap that runs ``AgentRowListOpenCommand``) and the clicks of
  /// the buttons in the row. The modifier stands on the row element, so its
  /// Focus accessibility action is an action of the row, and the elements of
  /// the content keep only their own actions.
  ///
  /// - Parameter element: The row element.
  /// - Returns: The row element, with the click that selects it.
  @ViewBuilder private func selectsOnClick(_ element: some View) -> some View {
    switch trigger {
    case .doubleClick:
      element.focusesScopeOnClick()
    case .click:
      element
    }
  }

  /// Opens the row, or selects it when it does not open: the accessibility
  /// action of the row.
  private func activate() {
    (open ?? select)()
  }
}

#Preview("Rows") {
  AgentRowList(
    PreviewFixtures.suggestions, id: \.self,
    scope: AgentRowListScope(list: FocusSegment(kind: "previewList"), rowKind: "previewRow")
  ) { suggestion in
    Text(suggestion)
  }
  .scrollContentMargins(\.tile.margin)
}

#Preview("Sections") {
  AgentRowList(
    sections: [
      AgentRowSection(
        id: "pinned", title: "Pinned", items: Array(PreviewFixtures.suggestions.prefix(1))),
      AgentRowSection(
        id: "recent", title: "Recent", items: Array(PreviewFixtures.suggestions.dropFirst()),
        detail: "Reading 1,240 of 4,427"),
    ],
    id: \.self,
    scope: AgentRowListScope(list: FocusSegment(kind: "previewList"), rowKind: "previewRow"),
    openOn: .click, density: .compact, onOpen: { _ in }
  ) { suggestion in
    // The last row shows the icon of its source (TestudoApp D212).
    if suggestion == PreviewFixtures.suggestions.last {
      Label {
        Text(suggestion)
      } icon: {
        AgentRowSourceIcon(.symbol(.tool(.execute)), name: "Claude Code")
      }
    } else {
      Text(suggestion)
    }
  }
  .scrollContentMargins(\.tile.margin)
}

#Preview("A current row and a menu around each row") {
  AgentRowList(
    PreviewFixtures.suggestions, id: \.self,
    scope: AgentRowListScope(list: FocusSegment(kind: "previewList"), rowKind: "previewRow"),
    openOn: .click, density: .compact, current: PreviewFixtures.suggestions.first, onOpen: { _ in }
  ) { suggestion in
    Text(suggestion)
  }
  .wrappingRows { row, suggestion in
    row.contextMenu { EditorMenuItem(suggestion) {} }
  }
  .scrollContentMargins(\.tile.margin)
}

#Preview("Compact rows that open on a click") {
  AgentRowList(
    PreviewFixtures.suggestions, id: \.self,
    scope: AgentRowListScope(list: FocusSegment(kind: "previewList"), rowKind: "previewRow"),
    openOn: .click, density: .compact, onOpen: { _ in }
  ) { suggestion in
    Text(suggestion)
  }
  .scrollContentMargins(\.tile.margin)
}

/// Reads the focused path of the window below the command system of the list.
///
/// The list installs its own `.commandSystem(_:)`, so a reader in the list
/// itself stands above that system and reads `nil` when no ancestor installs
/// one. This view stands below it.
private struct AgentRowListFocusReader<Content: View>: View {
  /// The path of the leaf-most focused command scope of the window, which
  /// tells the selected row.
  @FocusedCommandPath private var focusedPath

  /// Builds the content from the focused path.
  let content: (FocusPath?) -> Content

  init(@ViewBuilder content: @escaping (FocusPath?) -> Content) {
    self.content = content
  }

  var body: some View { content(focusedPath) }
}
