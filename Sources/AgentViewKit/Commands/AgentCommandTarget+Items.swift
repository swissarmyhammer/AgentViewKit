import ACPMarkdown
import EditorCommands
import FoundationModelsACP
import FoundationModelsACPClient

/// The texts and the states of the items that the item verbs of a thread act
/// on (card ^twkd2yt): Copy Tool Call, Copy Request, Copy Session Title,
/// Show Details and the titles of the toggles.
///
/// Each verb reads its item from the payload: the item of the invocation
/// path, which ``AgentCommand`` writes there (``AgentCommandVerb/itemPayloadKey``).
extension AgentCommandTarget {
  // MARK: - Copy

  /// The text that a copy verb of an item copies, or `nil` when the payload
  /// names no item of the verb.
  ///
  /// - Parameters:
  ///   - verb: Copy Tool Call, Copy Request or Copy Session Title.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: The text, or `nil`.
  func itemCopyText(of verb: AgentCommandVerb, payload: CommandPayload?, in session: SessionModel) -> String? {
    switch verb {
    case .copyToolCall: toolCallMarkdown(payload: payload, in: session)
    case .copyRequest: requestText(payload: payload, in: session)
    case .copySessionTitle: crumbSession(payload: payload, of: session)?.displayTitle
    default: nil
    }
  }

  /// The Markdown of the tool call that the payload names, as Export as
  /// Markdown… writes it (``SessionMarkdownExport``), with no heading of the
  /// turn of the agent.
  ///
  /// The renderer heads each turn of the agent with a level 2 heading of the
  /// agent label. A document of one tool call is one turn, so the text after
  /// that heading is the Markdown of the call.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: The Markdown, or `nil` when the payload names no tool call
  ///   that the agent sent.
  func toolCallMarkdown(payload: CommandPayload?, in session: SessionModel) -> String? {
    guard let id = AgentCommandPayload.string(AgentCommandPayload.toolCallKey, in: payload),
      let entry = session.wireEntries.first(where: { Self.toolCallId(of: $0) == id })
    else { return nil }
    let labels = MarkdownExportLabels.catalog
    let markdown = SessionMarkdown.render(
      entries: [entry], options: SessionMarkdown.Options(includeThoughts: false, labels: labels))
    let heading = SessionMarkdown.turnHeading(labels.agent)
    guard markdown.hasPrefix(heading) else { return nil }
    return String(markdown.dropFirst(heading.count)).trimmingCharacters(in: .newlines)
  }

  /// The raw `toolCallId` of a tool call entry of the merge engine, or `nil`
  /// for an entry of another kind.
  ///
  /// - Parameter entry: The entry.
  /// - Returns: The id.
  private static func toolCallId(of entry: SessionEntry) -> String? {
    if case .toolCall(let call) = entry.kind { call.toolCallId.rawValue } else { nil }
  }

  /// The text of the request card that the payload names: the title and the
  /// description of a permission request, with a blank line between them,
  /// or the question of an elicitation.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: The text, or `nil` when the payload names no pending request.
  func requestText(payload: CommandPayload?, in session: SessionModel) -> String? {
    guard let id = AgentCommandPayload.string(AgentCommandPayload.requestKey, in: payload) else { return nil }
    if let permission = session.pendingPermissions.first(where: { $0.id.uuidString == id }) {
      let texts = [permission.request.title, permission.request.description].compactMap(\.self)
      return ThreadExporter.markdown(ofTexts: texts, templates: .bundled)
    }
    return session.pendingElicitations.first { $0.id.uuidString == id }?.request.message
  }

  /// The session of the crumb that the payload names: the shown session or
  /// one of its ancestors, the sessions of the crumbs of the session path.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The shown session.
  /// - Returns: The session, or `nil` when the payload names no session of
  ///   the path.
  func crumbSession(payload: CommandPayload?, of session: SessionModel) -> SessionModel? {
    guard let id = AgentCommandPayload.string(AgentCommandPayload.sessionKey, in: payload) else { return nil }
    return sequence(first: session, next: \.parent).first { $0.sessionId.rawValue == id }
  }

  // MARK: - Error rows

  /// The error entry of the transcript that the payload names.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: The transcript entry, or `nil` when the payload names no
  ///   error entry.
  func errorEntry(payload: CommandPayload?, in session: SessionModel) -> TranscriptEntry? {
    let transcript = session.transcript
    guard let key = AgentCommandPayload.string(AgentCommandPayload.entryKey, in: payload),
      let position = transcript.position(ofRowKey: key),
      case .error = transcript[position]
    else { return nil }
    return transcript[position]
  }

  // MARK: - Titles

  /// The title of `verb` for the state of the target: Collapse All when
  /// each row is expanded, Hide Details when the error row of the payload
  /// shows its details, and the fixed title of the verb otherwise (HIG
  /// Menus, "Toggled items").
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, with the item of the path.
  /// - Returns: The title.
  func title(of verb: AgentCommandVerb, payload: CommandPayload?) -> String {
    guard let session, let store = expandedBlocks else { return verb.title }
    let isOn =
      switch verb {
      case .toggleExpandAll: Self.isEachRowExpanded(of: session, in: store)
      case .toggleErrorDetails: errorEntry(payload: payload, in: session).map(store.isExpanded(entry:)) == true
      default: false
      }
    return verb.title(isOn: isOn)
  }

  /// Tells if each row of the session is expanded, so Expand All collapses
  /// each row. A session with no row has no row to collapse.
  ///
  /// - Parameters:
  ///   - session: The session model.
  ///   - store: The store of the expanded rows.
  /// - Returns: `true` when the transcript has rows and each is expanded.
  static func isEachRowExpanded(of session: SessionModel, in store: ExpandedBlocksStore) -> Bool {
    let transcript = session.transcript
    return !transcript.isEmpty && transcript.allSatisfy { store.isExpanded(entry: $0) }
  }
}

extension SessionMarkdown {
  /// The level 2 heading of a turn that the renderer writes, with the blank
  /// line after it.
  ///
  /// - Parameter name: The name of the sender of the turn.
  /// - Returns: The heading text.
  static func turnHeading(_ name: String) -> String {
    "## \(name)\n\n"
  }
}
