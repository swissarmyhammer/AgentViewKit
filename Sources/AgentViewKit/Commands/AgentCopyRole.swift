import EditorCommands

/// Edit > Copy at one scope of a thread: the standard role `std.copy`, which
/// runs the copy verb of the focused item (HIG The menu bar: Copy
/// "Duplicates the selected data"; card ^twkd2yt).
///
/// Each scope of ``AgentKeymap/copyRoleVerbs`` binds the role to one value
/// of this command, with the copy verbs of that scope. A role binding gets no
/// path when it makes its command, so the command picks its verb at the
/// invocation path (``verb(at:)``): the verb of the innermost item of the
/// path that one of the verbs copies. At a tool call that is Copy Tool Call,
/// at a message or at an item in a message it is Copy Message. A verb that
/// copies no item, Copy Thread, is the verb where no item of the path can
/// copy. Each binding offers the role (`ClaimPolicy.offers`), so a verb that
/// is not available goes on to the binding of an enclosing scope.
///
/// The command runs its verb as the command of that verb does
/// (``AgentCommand``), so Edit > Copy, the menu row of the verb and the
/// palette copy the same text.
nonisolated struct AgentCopyRole: EditorCommands.Command {
  /// The copy verbs of the scope, in the order of their choice.
  let verbs: [AgentCommandVerb]

  /// The target that the commands act on.
  weak let target: AgentCommandTarget?

  /// The payload of the dispatch, or `nil`.
  let payload: CommandPayload?

  /// The id of the first verb of the scope. The role, and not the id, names
  /// the command in each surface.
  var id: CommandID { verbs.first?.id ?? AgentCommandVerb.copyThread.id }

  /// The title of the first verb of the scope.
  var title: String { verbs.first?.title ?? AgentCommandVerb.copyThread.title }

  func availability(in context: CommandContext) -> Availability {
    command(at: context.path).availability(in: context)
  }

  func run(in context: CommandContext) -> Bool {
    command(at: context.path).run(in: context)
  }

  /// The command of the verb of `path`.
  ///
  /// - Parameter path: The invocation path.
  /// - Returns: The command of ``verb(at:)``.
  private func command(at path: FocusPath) -> AgentCommand {
    AgentCommand(verb: verb(at: path), target: target, payload: payload)
  }

  /// The verb that the role runs at `path`: the verb whose item is the
  /// innermost item of the path that a verb copies, or the verb that copies
  /// no item when no such item is on the path, or else the first verb.
  ///
  /// - Parameter path: The invocation path.
  /// - Returns: The verb.
  func verb(at path: FocusPath) -> AgentCommandVerb {
    let segments = path.segments
    let itemVerb = segments.indices.reversed().lazy.compactMap { index in
      verbs.first { $0.itemKinds.contains(segments[index].kind) }
    }.first
    return itemVerb ?? verbs.first { $0.itemKinds.isEmpty } ?? verbs.first ?? .copyThread
  }
}
