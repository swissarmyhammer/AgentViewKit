import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import OSLog
import SwiftUI

/// A function that gives the `MCPServerStatus` of the MCP server that a tool
/// call waits for, or `nil` when the call does not wait for a server.
public typealias ToolCallConnectionStateProvider = @MainActor (ToolCallEntry) -> MCPServerStatus?

extension EnvironmentValues {
  /// The function that gives the server status of a tool call that waits
  /// for an MCP server (plan.md §12).
  ///
  /// ``ToolCallView`` shows the status of the server, as its status symbol
  /// with no text (``StatusSymbol``), when the function gives a status. The
  /// label of the status is the help tag and the accessibility label of the
  /// symbol. The value is
  /// `nil` until a host sets a function with
  /// ``SwiftUI/View/toolCallConnectionState(_:)``.
  @Entry public var toolCallConnectionState: ToolCallConnectionStateProvider? = nil

  /// Whether each ``ToolCallView`` shows its header and its waiting status
  /// only (card ^sb4pnc7).
  ///
  /// When the value is `true`, a tool call shows no expanded body (no raw
  /// input, no raw output and no content parts) and no control that expands
  /// it. The height cache of a thread reads the same value, so the heights
  /// of the static rows stay exact. The value is `false` until a host sets
  /// it with ``SwiftUI/View/toolCallOutputHidden(_:)``.
  @Entry public var toolCallOutputHidden = false
}

extension View {
  /// Sets the function that gives the server status of each tool call in
  /// this view.
  ///
  /// Give the status of the server from `SessionModel.mcpServers` for a call
  /// that waits for that server. ``ToolCallView`` then shows the status of
  /// the server in its row. Give `nil` for each other call.
  ///
  /// - Parameter provider: The function that gives the server status of a
  ///   tool call, or `nil` for no server status.
  /// - Returns: A view that gives `provider` to its subtree.
  public func toolCallConnectionState(_ provider: ToolCallConnectionStateProvider?) -> some View {
    environment(\.toolCallConnectionState, provider)
  }

  /// Shows each tool call in this view with its header and its status only:
  /// no expanded body, and no expand control.
  ///
  /// The header keeps the symbol of the kind, the title and the status of
  /// the call. The "Waiting for Your Answer" status stays below the header.
  /// A change of the value computes the heights of the rows of a thread
  /// again.
  ///
  /// - Parameter hidden: `true` to hide the output of each tool call.
  /// - Returns: A view that gives `hidden` to its subtree.
  public func toolCallOutputHidden(_ hidden: Bool) -> some View {
    environment(\.toolCallOutputHidden, hidden)
  }
}

/// A tool call as a compact row that expands (plan.md §3.8
/// "Tool call view", §5, §9 C).
///
/// The view shows a `ToolCallEntry` of a `SessionModel`. It uses the ACP kind
/// and status types, and draws each kind as its EditorKit symbol
/// (`EditorSymbol`) and each status as its EditorKit status token
/// (`EditorStatus`).
///
/// The row shows the symbol of the kind, the `title` as the label, and a
/// status symbol:
///
/// - A pending or running call shows its status symbol with the variable
///   color effect, and no separate spinner.
/// - The status symbol changes with the replace transition, and it bounces
///   when the call completes.
/// - A failed, cancelled, lost, or unknown call shows its own symbol and
///   label. See ``ToolStatusSymbol`` for the lost status.
///
/// When the host gives a server status for the entry, the row also shows that
/// status as EditorKit's `EditorStatusLabel`, with the identifier
/// ``ConnectionRow/statusIdentifier(for:)``. See
/// ``SwiftUI/View/toolCallConnectionState(_:)``.
///
/// A press on the row expands the call. The expanded body shows the
/// locations as path chips, the raw input and the raw output as JSON in a
/// ``CodeBlockView``, and each part of the content. Each file shows once: a
/// location that a diff part shows as a ``DiffView`` file chip has no path
/// chip (card ^tgjr9xg). A press on a path chip
/// selects its file in the inspector, as a message attachment does, and the
/// context menu of the chip shows the ``AgentAttachmentVerb`` commands for
/// the file. Each part of the content shows this way:
///
/// - A block shows through ``ContentBlockView``. The text of an `execute`
///   call that has no terminal shows through ``CommandOutputView``.
/// - A diff shows through ``DiffView``, with the renderer of
///   ``SwiftUI/View/diffRenderer(_:)`` and the actions of
///   ``SwiftUI/View/diffActions(_:)``. A structured ACP diff with no
///   `git_patch` text shows the file of each change. The call is the tile of
///   the diff (``DiffPlace/toolCall``), so the file chips and the patch start
///   on the leading edge of the other blocks of the body.
/// - A terminal reference shows a label with the id of the terminal. The
///   `TerminalEntry` of the terminal has its own row in the transcript.
/// - Unknown content shows through ``UnknownItemView``.
///
/// An entry whose `name` has a registration in the
/// ``SwiftUI/EnvironmentValues/toolCallRegistry`` shows the registered view
/// in place of the default body. See ``SwiftUI/View/toolCallView(named:_:)``.
///
/// Under the row of an entry that links a pending elicitation of the
/// ``SwiftUI/EnvironmentValues/sessionModel``
/// (`ToolCallEntry.linkedElicitationIDs`), the view shows one "Waiting for
/// your answer" button (identifier ``waitingIdentifier(for:)``). The button
/// shows also while the call is collapsed. A press calls
/// `SessionModel.bringToFront(toolCall:)`, and the ``RequestDeck`` then shows
/// the card of the elicitation at the front and moves the focus into it. The
/// view shows no form for an elicitation or a permission request: the deck is
/// the only place to answer. With no session model in the environment, the
/// view shows no status. If the app shows no deck, a press has no visible
/// effect. While an accepted URL mode elicitation that names the call waits
/// for the end of the flow in the browser (`awaitingURLCompletions`), the
/// status is the text "Waiting for <host>", with the same identifier.
///
/// Under ``SwiftUI/View/toolCallOutputHidden(_:)``, the view shows the
/// header and the waiting status only. The header is then not a button, and
/// it shows no disclosure symbol.
///
/// The user decision is in the ``ExpandedBlocksStore`` of the environment,
/// keyed by the row key of the entry. An entry with no decision uses the
/// ``ExpandedBlocksStore/defaultExpanded`` policy of the store. The row reads
/// the
/// policy, so a policy that reads the status opens the call when the model
/// sets that status. When the environment has no store, the view uses a
/// store of its own.
///
/// The row and the label of the call read the status. The view itself and the
/// expanded body do not. Thus a status change evaluates the row and the label,
/// and not the expanded body.
///
/// In an agent command scope, the view is in the item scope
/// `agentToolCall:<toolCallId>`, with the context menu of that scope (AVK-7c).
/// The id is the ACP `toolCallId` of the entry, not its row key. The scope
/// gives the `ToolCallEntry` as its live subject. The context menu shows no
/// agent verb. It shows the commands that a host or another kit registers
/// with `requires: .enclosing(AgentScopeKind.toolCall)`.
public struct ToolCallView: View {
  /// The start of the accessibility identifier of each call.
  public static let identifierPrefix = "tool-call-"

  /// The start of the ``BodyEvaluationCounter`` key of each row.
  public static let rowCounterPrefix = "tool-row-"

  /// The start of the ``BodyEvaluationCounter`` key of each expanded body.
  public static let bodyCounterPrefix = "tool-body-"

  /// The end of the accessibility identifier of the row button.
  static let toggleSuffix = "-toggle"

  /// The end of the accessibility identifier of the expanded body.
  static let bodySuffix = "-body"

  /// The end of the accessibility identifier of the location chips.
  static let locationsSuffix = "-locations"

  /// The part of the accessibility identifier of a location chip before its
  /// index.
  static let locationInfix = "-location-"

  /// The end of the accessibility identifier of the raw input.
  static let inputSuffix = "-input"

  /// The end of the accessibility identifier of the raw output.
  static let outputSuffix = "-output"

  /// The part of the accessibility identifier of a content part before its
  /// index.
  static let contentInfix = "-content-"

  /// The end of the accessibility identifier of the waiting status.
  static let waitingSuffix = "-waiting"

  /// The language of the code blocks that show the raw input and output.
  static let jsonLanguage = "json"

  /// The keys of the command in the raw input of an `execute` call.
  static let commandKeys = ["command", "cmd"]

  /// The keys of the exit code in the raw output of an `execute` call.
  static let exitCodeKeys = ["exitCode", "exit_code"]

  /// The tool call entry to show.
  let entry: ToolCallEntry

  /// The store that the view uses when the environment has no store.
  @State private var ownStore = ExpandedBlocksStore()

  @Environment(\.expandedBlocksStore) private var environmentStore
  @Environment(\.toolCallRegistry) private var toolCallRegistry
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.toolCallOutputHidden) private var outputHidden

  /// Makes the tool call view of a tool call entry of a session transcript
  /// (plan.md §3.8).
  ///
  /// The view shows the `title` of the entry as its label. The identifiers
  /// and the counter keys of the view use the row key of the entry. See
  /// ``FoundationModelsACPClient/TranscriptEntry/ID/rowKey``.
  ///
  /// - Parameter entry: The tool call to show.
  public init(entry: ToolCallEntry) {
    self.entry = entry
  }

  // MARK: - Identifiers

  /// The accessibility identifier of the call of `id`.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>`.
  public static func identifier(for id: String) -> String {
    AccessibilityIdentifier.make(prefix: identifierPrefix, value: id)
  }

  /// The accessibility identifier of a part of the call of `id`.
  ///
  /// - Parameters:
  ///   - id: The row key of the entry.
  ///   - suffix: The end of the identifier, such as ``toggleSuffix``.
  /// - Returns: `tool-call-<id><suffix>`.
  static func suffixedIdentifier(for id: String, suffix: String) -> String {
    identifier(for: id) + suffix
  }

  /// The accessibility identifier of the row button that expands the call.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-toggle`.
  public static func toggleIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: toggleSuffix)
  }

  /// The accessibility identifier of the expanded body.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-body`.
  public static func bodyIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: bodySuffix)
  }

  /// The accessibility identifier of the location chips.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-locations`.
  public static func locationsIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: locationsSuffix)
  }

  /// The accessibility identifier of one location chip.
  ///
  /// - Parameters:
  ///   - id: The row key of the entry.
  ///   - index: The position of the location in the locations of the entry.
  /// - Returns: `tool-call-<id>-location-<index>`.
  public static func locationIdentifier(for id: String, index: Int) -> String {
    suffixedIdentifier(for: id, suffix: locationInfix + String(index))
  }

  /// The accessibility identifier of the raw input.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-input`.
  public static func inputIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: inputSuffix)
  }

  /// The accessibility identifier of the raw output.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-output`.
  public static func outputIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: outputSuffix)
  }

  /// The accessibility identifier of one part of the content.
  ///
  /// - Parameters:
  ///   - id: The row key of the entry.
  ///   - index: The position of the part in the content of the entry.
  /// - Returns: `tool-call-<id>-content-<index>`.
  public static func contentIdentifier(for id: String, index: Int) -> String {
    suffixedIdentifier(for: id, suffix: contentInfix + String(index))
  }

  /// The ``BodyEvaluationCounter`` key of the row of `id`.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-row-<id>`.
  public static func rowCounterKey(for id: String) -> String {
    BodyEvaluationKey.make(prefix: rowCounterPrefix, id: id)
  }

  /// The ``BodyEvaluationCounter`` key of the expanded body of `id`.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-body-<id>`.
  public static func bodyCounterKey(for id: String) -> String {
    BodyEvaluationKey.make(prefix: bodyCounterPrefix, id: id)
  }

  /// The title of the button of a call whose linked elicitation waits for
  /// an answer.
  static var waitingForAnswerTitle: String { String(localized: "Waiting for Your Answer", bundle: .module) }

  /// The accessibility identifier of the waiting status of the call of `id`:
  /// "Waiting for Your Answer" or "Waiting for <host>".
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `tool-call-<id>-waiting`.
  public static func waitingIdentifier(for id: String) -> String {
    suffixedIdentifier(for: id, suffix: waitingSuffix)
  }

  /// The symbol of the "Waiting for <host>" status of a call whose URL
  /// elicitation waits for the end of the flow in the browser.
  static let urlWaitingSymbol = ItemStatus.pending.systemImage

  // MARK: - Text

  /// The label that VoiceOver reads for a call.
  ///
  /// - Parameters:
  ///   - title: The title of the call.
  ///   - status: The ACP progress of the call.
  /// - Returns: "<title>, <status>", such as "Read README.md, In progress".
  ///   An unknown status gives its wire value after its label.
  public static func accessibilityLabel(
    title: String, status: FoundationModelsACP.ToolCallStatus
  ) -> String {
    let shownTitle = displayTitle(title)
    let summary = EditorStatus(status).summary
    return String(
      localized: "tool-call.label", defaultValue: "\(shownTitle), \(summary)", bundle: .module,
      comment: "The VoiceOver label of a tool call: its title, then its status.")
  }

  /// The title that the row shows.
  ///
  /// - Parameter title: The title of the call.
  /// - Returns: `title`, or the localized "Tool call" from the String
  ///   Catalog when `title` is empty.
  static func displayTitle(_ title: String) -> String {
    title.isEmpty ? String(localized: "Tool call", bundle: .module) : title
  }

  /// The command in the raw input of an `execute` call.
  ///
  /// - Parameter rawInput: The raw input of the call.
  /// - Returns: The string value of the first command key, or the string
  ///   items of an array value joined with spaces. `nil` when there is no
  ///   command.
  static func command(from rawInput: FoundationModelsACP.JSONValue?) -> String? {
    guard case .object(let fields)? = rawInput else { return nil }
    for key in commandKeys {
      switch fields[key] {
      case .string(let command)?:
        return command
      case .array(let parts)?:
        let words = parts.compactMap { part in
          if case .string(let word) = part { word } else { nil }
        }
        if !words.isEmpty {
          return words.joined(separator: " ")
        }
      default:
        continue
      }
    }
    return nil
  }

  /// The exit code in the raw output of an `execute` call.
  ///
  /// - Parameter rawOutput: The raw output of the call.
  /// - Returns: The integer value of the first exit code key, or `nil`.
  static func exitCode(from rawOutput: FoundationModelsACP.JSONValue?) -> Int? {
    guard case .object(let fields)? = rawOutput else { return nil }
    return exitCodeKeys.lazy.compactMap { key in
      if case .number(let code)? = fields[key] { Int(exactly: code) } else { nil }
    }.first
  }

  // MARK: - Body

  /// The tile of the call: its header, its waiting status and, while the
  /// call is expanded and its output is not hidden, its content.
  public var body: some View {
    let id = entry.id.rowKey
    let store = environmentStore ?? ownStore
    let disclosure = TranscriptToolCallHeader.Disclosure(
      isExpanded: store.isExpanded(entry: .toolCall(entry)), outputHidden: outputHidden)
    return ContentTileStack {
      ToolCallHeader(entry: entry, store: store, disclosure: disclosure)
    } body: {
      ToolCallWaitingStatus(entry: entry)
      // An expanded call with nothing to show has the height of its header:
      // an empty body takes a tile gap below the header.
      let registration = toolCallRegistry.registration(named: entry.name)
      if disclosure.isExpanded, ToolCallBody.hasContent(entry: entry, registration: registration) {
        ToolCallBody(entry: entry, registration: registration, editorStyle: editorStyle)
          .equatable()
          .diffPlace(.toolCall)
          .environment(\.rowCardTail, true)
          .contentContainer(identifier: Self.bodyIdentifier(for: id))
      }
    }
    .rowCard()
    .contentContainer(identifier: Self.identifier(for: id))
    .modifier(ToolCallLabel(entry: entry))
    // The row is a container with this call as its one child. The second
    // hidden child keeps SwiftUI from merging the call into the row, so the
    // call keeps its identifier. See `contentContainer(identifier:)`.
    .background { Color.clear.accessibilityHidden(true) }
    .agentItemScope(AgentScopeKind.toolCall(entry.toolCallId.rawValue), subject: entry)
  }
}

/// The label that VoiceOver reads for a ``ToolCallView``: the title and the
/// status of the call.
///
/// The modifier reads the status, and ``ToolCallView`` does not. Thus a status
/// change evaluates the modifier, and the content of the call stays as it is.
private struct ToolCallLabel: ViewModifier {
  /// The tool call entry.
  let entry: ToolCallEntry

  // `Self.Content` names the content of the modifier, and not the content
  // type of FoundationModelsACP.
  func body(content: Self.Content) -> some View {
    content.accessibilityLabel(
      ToolCallView.accessibilityLabel(title: entry.shownTitle, status: ToolCallBackground.shownStatus(of: entry)))
  }
}

/// The row of a ``ToolCallView``: the button that expands the call (an
/// EditorKit `EditorPlainButton`), and the status of the MCP server the call
/// waits for. A call that cannot expand shows its header with no button
/// (``ToolCallHeaderControl``).
///
/// The row reads the status of the entry. The ``BodyEvaluationCounter`` key of
/// the row is ``ToolCallView/rowCounterKey(for:)``.
private struct ToolCallHeader: View {
  /// The tool call entry.
  let entry: ToolCallEntry

  /// The store of the user decisions.
  let store: ExpandedBlocksStore

  /// The disclosure state of the call.
  let disclosure: TranscriptToolCallHeader.Disclosure

  @Environment(\.toolCallConnectionState) private var connectionState
  @Environment(\.editorTheme) private var editorTheme

  /// The search mark of the row of the call, or `nil`.
  @Environment(\.transcriptSearchMark) private var searchMark

  var body: some View {
    let id = entry.id.rowKey
    #if DEBUG
      BodyEvaluationCounter.note(ToolCallView.rowCounterKey(for: id))
    #endif
    // A stale live call shows the lost status (`ToolCallBackground`).
    let status = ToolCallBackground.shownStatus(of: entry)
    let header = TranscriptToolCallHeader(
      title: ToolCallView.displayTitle(entry.shownTitle), kind: entry.shownKind, status: status,
      disclosure: disclosure)
    let serverStatus = connectionState?(entry)
    let showsCaption = ToolCallBackground.showsBackgroundCaption(entry, shownStatus: status)
    // The status of the MCP server takes the place of the status of the
    // call in the status column, so each row shows one status symbol in one
    // column (the user, 2026-12-05). The server status and the background
    // caption stand in an overlay with the columns of the header
    // (`RowHeader`), not in the button, so each keeps its own accessibility
    // element. The header keeps the place of the two.
    let covered = ToolCallHeaderCover(status: serverStatus != nil, caption: showsCaption)
    return ToolCallHeaderControl(
      header: header, title: title, identifier: ToolCallView.toggleIdentifier(for: id), covered: covered
    ) {
      store.toggle(entry: .toolCall(entry))
    }
    .overlay {
      if covered.isAny {
        RowHeader {
          EmptyView()
        } title: {
          EmptyView()
        } detail: {
          if showsCaption {
            BackgroundRunCaption()
          }
        } status: {
          if let serverStatus {
            StatusSymbol(status: EditorStatus(serverStatus), identifier: ConnectionRow.statusIdentifier(for: serverStatus))
          }
        }
      }
    }
  }

  /// The title of the call. In the row of a search hit with terms, each
  /// match of a term has the find highlight of the theme, the stronger one
  /// when the hit is current (TestudoApp D207 (f)).
  private var title: Text {
    let shown = ToolCallView.displayTitle(entry.shownTitle)
    guard let searchMark, !searchMark.terms.isEmpty else { return Text(shown) }
    let highlighted = TranscriptSearchMatches.highlighted(
      shown, terms: searchMark.terms, highlight: searchMark.highlight(in: editorTheme))
    return Text(highlighted)
  }
}

/// The header of a ``ToolCallView``: the button that expands the call
/// (``ToolCallToggle``), or, for a call whose output is hidden, the header
/// with no button (``ToolCallStillHeader``).
///
/// ``ToolCallView`` shows it, and the flat form of a static row draws a
/// picture of it (``TranscriptChromeLine/toolCallHeader(_:)``). Thus the row
/// and the picture make the same choice.
struct ToolCallHeaderControl: View {
  /// The header data: the title, the kind, the status and the disclosure
  /// state.
  let header: TranscriptToolCallHeader

  /// The title as the header shows it, such as with the find highlight.
  let title: Text

  /// The accessibility identifier of the button, such as
  /// ``ToolCallView/toggleIdentifier(for:)``.
  let identifier: String

  /// The parts of the header that an overlay of the row shows.
  var covered = ToolCallHeaderCover()

  /// The action of a press on the button: it expands or collapses the call.
  let action: @MainActor () -> Void

  var body: some View {
    switch header.disclosure {
    case .hidden:
      ToolCallStillHeader(header: header, title: title, covered: covered)
    case .collapsed, .expanded:
      ToolCallToggle(header: header, title: title, covered: covered, action: action)
        .accessibilityValue(
          header.disclosure.isExpanded ? Text("Expanded", bundle: .module) : Text("Collapsed", bundle: .module)
        )
        .accessibilityIdentifier(identifier)
    }
  }
}

/// The button of the header of a ``ToolCallView``, which expands the call:
/// an EditorKit `EditorPlainButton` (the theme, and the one focus ring of
/// EditorKit) around the symbol of the kind, the title, the status symbol
/// and the disclosure symbol.
///
/// ``ToolCallHeaderControl`` shows it for a call that can expand (card
/// ^9ync5h3).
struct ToolCallToggle: View {
  /// The header data: the title, the kind, the status and the open state.
  let header: TranscriptToolCallHeader

  /// The title as the button shows it, such as with the find highlight.
  let title: Text

  /// The parts of the header that an overlay of the row shows.
  var covered = ToolCallHeaderCover()

  /// The action of a press: it expands or collapses the call.
  let action: @MainActor () -> Void

  var body: some View {
    EditorPlainButton(ToolCallView.accessibilityLabel(title: header.title, status: header.status), action: action) {
      ToolCallHeaderLabel(header: header, title: title, covered: covered)
        .contentShape(Rectangle())
    }
  }
}

/// The header of a ``ToolCallView`` whose output is hidden
/// (``SwiftUI/View/toolCallOutputHidden(_:)``): the label of the header with
/// no button and no disclosure symbol.
///
/// The label has the font and the tint that an EditorKit `EditorPlainButton`
/// gives its label, so the header has the look and the height of the
/// header with a button. The chrome rule of the height cache reads that
/// height (``TranscriptRowChrome/toolCall(_:)``).
struct ToolCallStillHeader: View {
  /// The header data: the title, the kind and the status.
  let header: TranscriptToolCallHeader

  /// The title as the header shows it, such as with the find highlight.
  let title: Text

  /// The parts of the header that an overlay of the row shows.
  var covered = ToolCallHeaderCover()

  @Environment(\.self) private var environment
  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    ToolCallHeaderLabel(header: header, title: title, covered: covered)
      .foregroundStyle(editorStyle.buttons.tint.style(in: environment))
  }
}

/// The parts of the header of a ``ToolCallView`` that an overlay of the row
/// shows in place of the header: the header keeps their place, and shows
/// nothing there.
nonisolated struct ToolCallHeaderCover: Hashable, Sendable {
  /// Whether the overlay shows the status of the MCP server in the status
  /// column, in place of the status of the call.
  var status = false

  /// Whether the overlay shows the background caption in the detail slot.
  var caption = false

  /// Whether the overlay shows a part.
  var isAny: Bool { status || caption }
}

/// The label of the header of a ``ToolCallView``: a ``RowHeader`` with the
/// symbol of the kind, the title, the chevron when the call can expand, and
/// the status symbol in the last column.
private struct ToolCallHeaderLabel: View {
  /// The header data: the title, the kind, the status and the open state.
  let header: TranscriptToolCallHeader

  /// The title as the label shows it, such as with the find highlight.
  let title: Text

  /// The parts of the header that an overlay of the row shows.
  let covered: ToolCallHeaderCover

  var body: some View {
    RowHeader {
      EditorSymbolImage(.tool(.init(header.kind)))
    } title: {
      RowTitle(title)
    } detail: {
      if covered.caption {
        // The overlay shows the caption. This copy keeps its place, so the
        // title does not go below the caption.
        BackgroundRunCaption().hidden().accessibilityHidden(true)
      }
    } action: {
      if header.disclosure != .hidden {
        RowChevron(isExpanded: header.disclosure.isExpanded)
      }
    } status: {
      if !covered.status {
        StatusGlyph(EditorStatus(header.status))
      }
    }
  }
}

/// The expanded body of a ``ToolCallView``.
///
/// The body reads the content, the locations, the raw input, the raw
/// output, and the kind of the call. It does not read the status, so a
/// status change does not evaluate it. An entry whose `name` has a
/// registration in the ``SwiftUI/EnvironmentValues/toolCallRegistry`` shows
/// the registered view in place of the default body.
///
/// The view has no environment property. ``ToolCallView`` reads the registry
/// and the style, and gives them to the view as values. SwiftUI can evaluate
/// the body of a view that reads the environment again after a change of the
/// parent, with no Equatable check. A view with no environment property evaluates
/// again only when `==` gives `false`. Apply `.equatable()` to the view.
///
/// The view keeps the function of the registration and the identity of the
/// registration as two values. In a hosted test, a stored registration value
/// with the function inside it made SwiftUI evaluate the body with no `==`
/// check. With two values, SwiftUI calls `==`.
///
/// The type has no padding byte. Until SwiftUI can call `==` for this type,
/// it compares the bytes of the old and the new value, and a padding byte can
/// differ between two equal values.
///
/// Swift puts each stored property, in the order of declaration, at the next
/// offset that is a multiple of its alignment. Thus the type has no padding
/// byte only when each property starts where the property before it ends.
/// `editorStyle` has alignment 8 and a size (73) that is not a multiple of 8, so it
/// must be the last property with alignment 8. `registrationID` (alignment 1)
/// comes after it. When you add a stored property, also add it to
/// `ViewValueLayoutTests.theToolCallBodyHasNoPaddingByte`. That test fails
/// when the type has a padding byte.
struct ToolCallBody: View, Equatable {
  /// The tool call entry to show.
  let entry: ToolCallEntry

  /// The registered view of the tool name of the entry, or `nil` for the
  /// default body.
  let renderer: ToolCallRegistry.Renderer?

  /// The shared style of the kit.
  let editorStyle: EditorStyle

  /// The identity of the registration of ``renderer``, or `nil` for the
  /// default body.
  let registrationID: ToolCallRegistry.Registration.ID?

  /// Makes the body of an entry.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry to show.
  ///   - registration: The registration of the tool name of the entry, or
  ///     `nil` for the default body.
  ///   - editorStyle: The shared style of the kit.
  init(entry: ToolCallEntry, registration: ToolCallRegistry.Registration?, editorStyle: EditorStyle) {
    self.entry = entry
    self.renderer = registration?.renderer
    self.registrationID = registration?.id
    self.editorStyle = editorStyle
  }

  /// Tells if the expanded body of an entry shows a view: a registered
  /// view, the link of an `agents` call, a location, the raw input, a part
  /// of the content or the raw output.
  ///
  /// ``ToolCallView`` shows no body for an entry with nothing to show, so
  /// the card of such a call has the height of its header, expanded or not.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry.
  ///   - registration: The registration of the tool name of the entry, or
  ///     `nil` for the default body.
  /// - Returns: `true` when the body shows a view.
  @MainActor static func hasContent(entry: ToolCallEntry, registration: ToolCallRegistry.Registration?) -> Bool {
    registration != nil || entry.rawInput != nil || entry.rawOutput != nil || !entry.content.isEmpty
      || !entry.locations.isEmpty || entry.childSession != nil
      || ToolCallChildLink.isFinishedAgentCall(name: entry.name, status: entry.status)
  }

  /// Tells whether two bodies show the same entry object in the same style,
  /// with the same registration of the tool name.
  ///
  /// A function value has no equality, so the check compares the identity of
  /// the registration. A new registration for the tool name has a new
  /// identity, so the body shows the new registered view.
  ///
  /// - Parameters:
  ///   - lhs: A body.
  ///   - rhs: A body.
  /// - Returns: `true` when the two bodies show the same.
  static func == (lhs: ToolCallBody, rhs: ToolCallBody) -> Bool {
    lhs.entry === rhs.entry
      && lhs.editorStyle == rhs.editorStyle
      && lhs.registrationID == rhs.registrationID
  }

  var body: some View {
    let id = entry.id.rowKey
    #if DEBUG
      BodyEvaluationCounter.note(ToolCallView.bodyCounterKey(for: id))
    #endif
    return Group {
      if let renderer {
        renderer(entry)
      } else {
        defaultBody(id: id)
      }
    }
  }

  /// One view of the default body.
  private enum Item {
    /// The location chips.
    case locations([ToolCallLocationChips.Location])

    /// The raw input.
    case input(FoundationModelsACP.JSONValue)

    /// One part of the content, with its position in the content.
    case part(Int, ToolCallPart)

    /// The raw output.
    case output(FoundationModelsACP.JSONValue)
  }

  /// The views of the default body, from the top.
  ///
  /// - Parameters:
  ///   - locations: The location chips that the body shows.
  ///   - parts: The parts of the content.
  /// - Returns: The views.
  private func items(locations: [ToolCallLocationChips.Location], parts: [ToolCallPart]) -> [Item] {
    (locations.isEmpty ? [] : [.locations(locations)])
      + (entry.rawInput.map { [.input($0)] } ?? [])
      + parts.enumerated().map { .part($0.offset, $0.element) }
      + (entry.rawOutput.map { [.output($0)] } ?? [])
  }

  /// Tells if a view of the default body is a section of the card of the
  /// call (``SwiftUI/View/rowCardSection(fill:)``): a code block of the raw
  /// input or output, or the output of a command.
  ///
  /// - Parameters:
  ///   - item: The view.
  ///   - showsCommandOutput: `true` when a text block shows through
  ///     ``CommandOutputView``.
  /// - Returns: `true` for a section.
  private static func isSection(_ item: Item, showsCommandOutput: Bool) -> Bool {
    switch item {
    case .locations: false
    case .input, .output: true
    case .part(_, let part): part.isCommandOutput(showsCommandOutput: showsCommandOutput)
    }
  }

  /// The default body: the locations, the raw input, each part of the
  /// content, and the raw output.
  ///
  /// The tile gap stands between two views. Two sections that are adjacent
  /// have no gap: one rule divides them. The last view is the end of the
  /// card of the call.
  ///
  /// - Parameter id: The text identity of the call.
  /// - Returns: The body view.
  private func defaultBody(id: String) -> some View {
    let parts = entry.parts
    let locations = Self.chipLocations(entry.locations, notShownBy: parts, id: id)
    let showsCommandOutput = entry.shownKind == .execute && !parts.contains(where: \.isTerminal)
    let items = items(locations: locations, parts: parts)
    let sections = items.map { Self.isSection($0, showsCommandOutput: showsCommandOutput) }
    return VStack(alignment: .leading, spacing: .zero) {
      ToolCallChildLink(entry: entry)
        .padding(.bottom, editorStyle.tile.gap)
      ForEach(items.indices, id: \.self) { index in
        let joinsPrevious = index > 0 && sections[index] && sections[index - 1]
        let joinsNext = index + 1 < items.count && sections[index] && sections[index + 1]
        itemView(items[index], id: id, showsCommandOutput: showsCommandOutput)
          .environment(\.rowCardTail, index == items.count - 1)
          .environment(\.rowCardSectionJoinsNext, joinsNext)
          .padding(.top, index == 0 || joinsPrevious ? .zero : editorStyle.tile.gap)
      }
    }
  }

  /// One view of the default body.
  ///
  /// - Parameters:
  ///   - item: The view to make.
  ///   - id: The text identity of the call.
  ///   - showsCommandOutput: `true` when a text block shows through
  ///     ``CommandOutputView``.
  /// - Returns: The view.
  @ViewBuilder private func itemView(_ item: Item, id: String, showsCommandOutput: Bool) -> some View {
    switch item {
    case .locations(let locations):
      ToolCallLocationChips(locations: locations)
        .contentContainer(identifier: ToolCallView.locationsIdentifier(for: id))
    case .input(let rawInput):
      jsonBlock(
        rawInput, title: String(localized: "Input", bundle: .module),
        identifier: ToolCallView.inputIdentifier(for: id))
        .contentContainer(identifier: ToolCallView.inputIdentifier(for: id))
    case .part(let index, let part):
      partView(part, index: index, showsCommandOutput: showsCommandOutput)
        .contentContainer(identifier: ToolCallView.contentIdentifier(for: id, index: index))
    case .output(let rawOutput):
      jsonBlock(
        rawOutput, title: String(localized: "Output", bundle: .module),
        identifier: ToolCallView.outputIdentifier(for: id))
        .contentContainer(identifier: ToolCallView.outputIdentifier(for: id))
    }
  }

  /// The locations that no diff part shows, so that each file of the call
  /// shows once (card ^tgjr9xg). A diff part shows each of its files as a
  /// ``DiffView`` file chip, so a location of the same file has no location
  /// chip. See ``DiffSummary/FileSummary/hasPath(_:)``.
  ///
  /// Each chip keeps the position of its location in `locations` in its
  /// identifier (``locationIdentifier(for:index:)``), so the identifier of a
  /// chip stays the same when the call hides another location.
  ///
  /// - Parameters:
  ///   - locations: The locations of the entry.
  ///   - parts: The parts of the content of the entry.
  ///   - id: The row key of the entry, for the identifier of each chip.
  /// - Returns: The chip location of each other location, in order.
  static func chipLocations(
    _ locations: [FoundationModelsACP.ToolCallLocation], notShownBy parts: [ToolCallPart], id: String
  ) -> [ToolCallLocationChips.Location] {
    let diffFiles = parts.flatMap { part -> [DiffSummary.FileSummary] in
      guard case .diff(let diff) = part else { return [] }
      return DiffSummary.files(of: diff)
    }
    return locations.enumerated()
      .filter { _, location in !diffFiles.contains { $0.hasPath(location.path.rawValue) } }
      .map { index, location in
        ToolCallLocationChips.Location(
          path: location.path.rawValue, line: location.line.map { Int($0.rawValue) },
          identifier: ToolCallView.locationIdentifier(for: id, index: index))
      }
  }

  /// The locations of the call for its diffs (``DiffFileLocation``).
  ///
  /// - Parameters:
  ///   - locations: The locations of the entry.
  ///   - id: The row key of the entry.
  /// - Returns: A location for each location of the entry.
  static func diffLocations(
    _ locations: [FoundationModelsACP.ToolCallLocation], id: String
  ) -> [ToolCallLocationChips.Location] {
    locations.enumerated().map { index, location in
      ToolCallLocationChips.Location(
        path: location.path.rawValue, line: location.line.map { Int($0.rawValue) },
        identifier: ToolCallView.locationIdentifier(for: id, index: index))
    }
  }

  /// A JSON value as a code block in a nested code block scope. The header
  /// shows the title.
  ///
  /// The editor of the block can take the focus. The nested scope keeps it
  /// out of the landing of the card scope, so a `nav.*` move or a jump on
  /// the card gives the focus to the beacon of the card, as on an answer
  /// with code blocks (``AgentItemScope``). The scope also gives Copy Code
  /// Block the JSON text.
  ///
  /// - Parameters:
  ///   - value: The value to show.
  ///   - title: The text in the header of the block.
  ///   - identifier: The id of the block, unique in the thread.
  /// - Returns: The code block.
  private func jsonBlock(_ value: FoundationModelsACP.JSONValue, title: String, identifier: String) -> some View {
    let code = value.prettyPrinted
    return CodeBlockView(code: code, language: ToolCallView.jsonLanguage, filename: title)
      .agentCodeBlockScope(AgentScopeKind.codeBlock(identifier: identifier), code: code)
  }

  /// The view of one part of the content.
  ///
  /// - Parameters:
  ///   - part: The part to show.
  ///   - index: The position of the part in the content.
  ///   - showsCommandOutput: `true` when a text block shows through
  ///     ``CommandOutputView``.
  /// - Returns: The view of the part.
  @ViewBuilder
  private func partView(_ part: ToolCallPart, index: Int, showsCommandOutput: Bool) -> some View {
    let partID = ToolCallView.contentIdentifier(for: entry.id.rowKey, index: index)
    switch part {
    case .block(let block):
      if showsCommandOutput, case .text(let text) = block {
        // The header of the call shows the command and the status of the
        // call, so the section shows them no second time (the user,
        // 2026-12-06).
        CommandOutputView(
          command: ToolCallView.command(from: entry.rawInput),
          output: text.text,
          exitCode: ToolCallView.exitCode(from: entry.rawOutput),
          place: .toolCall)
      } else {
        ContentBlockView(block: block, id: partID)
      }
    case .diff(let diff):
      DiffView(diff: diff)
        .environment(\.diffFileLocations, Self.diffLocations(entry.locations, id: entry.id.rowKey))
    case .terminal(let terminalID):
      ToolCallTerminalLabel(terminalID: terminalID)
    case .unknown(let kind, let raw):
      UnknownItemView(kind: kind, raw: raw, id: partID)
    }
  }
}

/// The label of a terminal part of a ``ToolCallBody``.
///
/// ``ToolCallBody`` has no environment property, so the label reads the
/// secondary text of the theme in a view of its own.
private struct ToolCallTerminalLabel: View {
  /// The identifier of the terminal.
  let terminalID: String

  @Environment(\.themeSecondary) private var themeSecondary

  var body: some View {
    Label(
      String(localized: "Terminal \(terminalID)", bundle: .module),
      columnSymbol: EditorSymbol.tool(.execute).systemImage
    )
    .foregroundStyle(themeSecondary)
  }
}

/// The "Waiting for Your Answer" status of a tool call entry that links a
/// pending elicitation (plan.md §3.2 "Pending requests", §3.8 "Tool call
/// view", deck design section 5).
///
/// The status is one button with a question symbol. A press calls
/// `SessionModel.bringToFront(toolCall:)`, which brings the oldest linked
/// elicitation to the front of the ``RequestDeck`` of the session. The deck
/// then moves the VoiceOver focus and the keyboard focus into its card. The
/// row shows no form, so the deck is the only place to answer.
///
/// The view reads `ToolCallEntry.linkedElicitationIDs` and the
/// `pendingElicitations` of the ``SwiftUI/EnvironmentValues/sessionModel``.
/// With no session model in the environment, or with no linked elicitation
/// that has a card, it shows no button. The identifier of the button is
/// ``ToolCallView/waitingIdentifier(for:)``.
///
/// The accept of a URL mode elicitation removes its link, and the session
/// model keeps the elicitation in `awaitingURLCompletions` until the flow in
/// the browser ends (deck design section 7). While an elicitation there names
/// the tool call (`toolCallId`), and no linked elicitation waits for an
/// answer, the view shows the text "Waiting for <host>" with the same
/// identifier, where <host> is `PendingElicitation.waitingHostName`: the
/// host of the URL, or the agent when the URL has no host.
private struct ToolCallWaitingStatus: View {
  /// The log of a link that the session model has no pending request for.
  private static let logger = Logger(subsystem: "AgentViewKit", category: "ToolCallView")

  /// The tool call entry.
  let entry: ToolCallEntry

  @Environment(\.sessionModel) private var session
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary

  var body: some View {
    if let session {
      if !Self.elicitations(linkedTo: entry, in: session).isEmpty {
        answerButton(session: session)
      } else if let host = Self.waitingHost(of: entry, in: session) {
        let text = String(localized: "Waiting for \(host)", bundle: .module)
        Label(text, columnSymbol: ToolCallView.urlWaitingSymbol)
          .font(editorTheme.font(for: .ui, style: .callout))
          .foregroundStyle(themeSecondary)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(text)
          .accessibilityIdentifier(ToolCallView.waitingIdentifier(for: entry.id.rowKey))
      }
    }
  }

  /// The "Waiting for Your Answer" button, which brings the linked
  /// elicitation to the front of the deck.
  ///
  /// - Parameter session: The session model of the entry.
  /// - Returns: The button.
  private func answerButton(session: SessionModel) -> some View {
    EditorToolbarButton(ToolCallView.waitingForAnswerTitle, systemImage: AgentSymbol.question) {
      session.bringToFront(toolCall: entry)
    }
    .accessibilityHint(Text("Shows the question", bundle: .module))
    .accessibilityIdentifier(ToolCallView.waitingIdentifier(for: entry.id.rowKey))
  }

  /// The host of the first accepted URL mode elicitation that names the tool
  /// call of `entry` and waits for the end of the flow.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry.
  ///   - session: The session model of the entry.
  /// - Returns: `PendingElicitation.waitingHostName` of the elicitation, or
  ///   `nil` when no such elicitation waits.
  private static func waitingHost(of entry: ToolCallEntry, in session: SessionModel) -> String? {
    session.awaitingURLCompletions.first { $0.toolCallId == entry.toolCallId }.map(\.waitingHostName)
  }

  /// The pending elicitations that are linked to `entry` and have a card.
  ///
  /// The session model keeps each link only while its elicitation is
  /// pending, so each link has a pending request. A link with no pending
  /// request stops a debug build, and the log records it in a release build.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry.
  ///   - session: The session model of the entry.
  /// - Returns: The pending elicitations of the session model, in link order.
  private static func elicitations(
    linkedTo entry: ToolCallEntry, in session: SessionModel
  ) -> [PendingElicitation] {
    let pending = session.pendingElicitations
    return entry.linkedElicitationIDs.compactMap { id in
      guard let elicitation = pending.first(where: { $0.id == id }) else {
        assertionFailure("The tool call links an elicitation that is not pending.")
        logger.error("A tool call links an elicitation that is not pending. The row does not show it.")
        return nil
      }
      return elicitation
    }
    .filter(ElicitationCard.hasCard(for:))
  }
}

#Preview("Tool call") {
  if let entry = PreviewFixtures.firstEntry(in: .previewSample, as: ToolCallEntry.self) {
    ToolCallView(entry: entry)
  }
}


/// The link of an `agents` tool call to its child session.
///
/// While the child session exists, the row shows an Open Session button that
/// opens the child from the nearest ``AgentThreadView``: the action of the
/// host (``AgentThreadView/threadOpenSession(_:)``), or the show of the child
/// in place. After the client removed the child, the row stays as history
/// and shows no button. The view shows nothing for a call that has no child,
/// and nothing outside a thread view.
struct ToolCallChildLink: View {
  /// The accessibility identifier of the button of a call.
  ///
  /// - Parameter id: The text identity of the call.
  /// - Returns: The identifier.
  static func identifier(for id: String) -> String { "tool-call-open-session-" + id }

  /// The title of the Open Session button.
  static var openTitle: String { String(localized: "Open Session", bundle: .module) }

  /// The accessibility identifier of the label of a finished call.
  ///
  /// - Parameter id: The text identity of the call.
  /// - Returns: The identifier.
  static func finishedIdentifier(for id: String) -> String { "tool-call-finished-" + id }

  /// Tells if a call is an `agents` call that ended.
  ///
  /// - Parameters:
  ///   - name: The tool name of the call, or `nil`.
  ///   - status: The status of the call.
  /// - Returns: `true` for a completed, failed or cancelled `agents` call.
  static func isFinishedAgentCall(name: String?, status: FoundationModelsACP.ToolCallStatus?) -> Bool {
    guard name == "agents" else { return false }
    switch status {
    case .completed, .failed, .cancelled: return true
    default: return false
    }
  }

  /// The tool call entry.
  let entry: ToolCallEntry

  @Environment(\.openSession) private var openSession

  var body: some View {
    let status = entry.status
    if let child = entry.childSession, !child.isClosed, let openSession {
      EditorButton(Self.openTitle, symbol: .action(.disclosure)) {
        openSession(child.sessionId)
      }
      .accessibilityIdentifier(Self.identifier(for: entry.id.rowKey))
      .accessibilityHint(child.displayTitle)
    } else if Self.isFinishedAgentCall(name: entry.name, status: status), openSession != nil {
      // The client removed the child. The row stays as history, with a short
      // label in place of the vanished button; the result is in the content.
      Text(String(localized: "Finished", bundle: .module))
        .foregroundStyle(.secondary)
        .accessibilityIdentifier(Self.finishedIdentifier(for: entry.id.rowKey))
    }
  }
}

/// The caption of a tool call whose work goes on in the background after the
/// tool returned (``ToolCallBackground``).
struct BackgroundRunCaption: View {
  /// The accessibility identifier of the caption.
  static let identifier = "tool-call-background"

  var body: some View {
    RowDetail(Text("Running in the background", bundle: .module))
      .accessibilityIdentifier(Self.identifier)
  }
}
