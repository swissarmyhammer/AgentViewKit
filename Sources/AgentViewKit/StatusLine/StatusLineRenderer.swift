import Foundation

/// One run of the status line: text, an SF Symbol, a bundled icon or a
/// gauge, in a style.
nonisolated public struct StatusLineSpan: Hashable, Sendable {
  /// What the run shows.
  public enum Content: Hashable, Sendable {
    /// A text.
    case text(String)
    /// An SF Symbol, by its name.
    case sfSymbol(String)
    /// A bundled icon, by its name, such as `swift`.
    case icon(String)
    /// The gauge of the `$gauge` reference of the `context` module: the
    /// used part of the context window, from 0 (empty) to 1 (full), and its
    /// percentage, or `nil` before the first `usage` update. The line draws
    /// it as a SwiftUI `Gauge` in the color of the style of the run. The
    /// plain text and the accessibility value of the run show the
    /// percentage, so that they show the number of the `$percentage` text
    /// of the module. Make it with ``StatusLineSpan/gauge(fraction:_:)``,
    /// which clamps the fraction.
    case gauge(fraction: Double, percentage: Int?)
  }

  /// What the run shows.
  public var content: Content
  /// The style of the run.
  public var style: StatusLineStyle

  /// Makes a run.
  ///
  /// - Parameters:
  ///   - content: What the run shows.
  ///   - style: The style of the run.
  public init(_ content: Content, style: StatusLineStyle) {
    self.content = content
    self.style = style
  }

  /// A text run.
  public static func text(_ text: String, _ style: StatusLineStyle) -> StatusLineSpan {
    StatusLineSpan(.text(text), style: style)
  }

  /// The run of a context gauge.
  ///
  /// - Parameters:
  ///   - fraction: The used part of the context window. A value below 0,
  ///     and a value that is not a number, give 0. A value above 1 gives 1.
  ///   - style: The style of the run. The arc of the gauge is a gradient
  ///     of the color of this style (``StatusLineGauge/arcStops(of:scheme:)``).
  /// - Returns: The run, with the fraction clamped to 0...1, and the
  ///   rounded percentage of the clamped fraction.
  public static func gauge(fraction: Double, _ style: StatusLineStyle) -> StatusLineSpan {
    let used = clamped(fraction)
    return StatusLineSpan(.gauge(fraction: used, percentage: percentage(of: used)), style: style)
  }

  /// The run of the gauge of a context window, with the percentage of the
  /// `$percentage` text of the `context` module
  /// (``StatusLineRenderer/percentage(used:size:)``). The fraction can round
  /// to a different percentage at a half-way value, such as 29 of 200.
  ///
  /// - Parameters:
  ///   - used: The tokens in the context window.
  ///   - size: The size of the context window, more than 0.
  ///   - style: The style of the run. The arc of the gauge is a gradient
  ///     of the color of this style (``StatusLineGauge/arcStops(of:scheme:)``).
  /// - Returns: The run, with the fraction clamped to 0...1.
  static func gauge(used: Int, size: Int, _ style: StatusLineStyle) -> StatusLineSpan {
    let fraction = clamped(Double(used) / Double(size))
    return StatusLineSpan(
      .gauge(fraction: fraction, percentage: StatusLineRenderer.percentage(used: used, size: size)), style: style)
  }

  /// A gauge fraction in 0...1.
  ///
  /// - Parameter fraction: The fraction.
  /// - Returns: 0 for a value below 0 and for a value that is not a number,
  ///   1 for a value above 1, and the fraction for other values.
  private static func clamped(_ fraction: Double) -> Double {
    fraction.isNaN ? emptyGauge : min(max(fraction, emptyGauge), fullGauge)
  }

  /// The fraction of an empty gauge.
  static let emptyGauge: Double = 0

  /// The fraction of a full gauge.
  static let fullGauge: Double = 1

  /// The accessibility value of the run: for a gauge, the used part of the
  /// context window, such as "42% of context used". Another run has no
  /// value of its own.
  public var accessibilityValue: String? {
    guard case .gauge(_, let percentage) = content else { return nil }
    return Self.gaugeAccessibilityValue(percentage: percentage)
  }

  /// The accessibility value of a gauge.
  ///
  /// - Parameter percentage: The used percentage of the context window, or
  ///   `nil` before the first `usage` update.
  /// - Returns: The localized text, such as "42% of context used", or "No
  ///   context use yet" for `nil`.
  static func gaugeAccessibilityValue(percentage: Int?) -> String {
    guard let percentage else { return String(localized: "No context use yet", bundle: .module) }
    return String(localized: "\(percentage)% of context used", bundle: .module)
  }

  /// The run of the empty gauge of a context with no known use: before the
  /// first `usage` update, or for a context window of size 0. It has no
  /// percentage, so it shows no number (the user, 2026-12-03: "0%" on a
  /// forked session whose real use is 8% is "clearly wrong").
  ///
  /// - Parameter style: The style of the run.
  /// - Returns: The run.
  static func unknownUseGauge(_ style: StatusLineStyle) -> StatusLineSpan {
    StatusLineSpan(.gauge(fraction: emptyGauge, percentage: nil), style: style)
  }

  /// The percentage of a gauge fraction, rounded.
  ///
  /// - Parameter fraction: The fraction, from 0 to 1.
  /// - Returns: The percentage, from 0 to 100.
  static func percentage(of fraction: Double) -> Int {
    Int((fraction * 100).rounded())
  }

  /// The run of a symbol.
  public static func symbol(_ symbol: StatusLineSymbol, _ style: StatusLineStyle) -> StatusLineSpan {
    switch symbol {
    case .text(let text): .text(text, style)
    case .sfSymbol(let name): StatusLineSpan(.sfSymbol(name), style: style)
    case .icon(let name): StatusLineSpan(.icon(name), style: style)
    }
  }

  /// The text of the run for VoiceOver and for a plain copy: the text, the
  /// name of an icon, nothing for an SF Symbol, and the percentage of a
  /// gauge, such as `42%`, or nothing for a gauge with no percentage.
  public var plainText: String {
    switch content {
    case .text(let text): text
    case .sfSymbol: ""
    case .icon(let name): name
    case .gauge(_, let percentage): percentage.map { "\($0)%" } ?? ""
    }
  }
}

/// One part of a rendered status line: the runs of one module, or literal
/// text of the format of the line.
nonisolated public struct StatusLinePiece: Hashable, Sendable {
  /// The module of the part, or `nil` for literal text.
  public var module: StatusLineModuleID?
  /// The runs of the part.
  public var spans: [StatusLineSpan]
  /// The narrower forms of the runs, from the widest to the narrowest. The
  /// line shows the widest form that fits its width. The `directory` module
  /// gives its path with fewer names of the middle.
  public var narrowerSpans: [[StatusLineSpan]]
  /// The accessibility value of the part, or `nil`. The `directory` module
  /// gives the full POSIX path of the folder.
  public var help: String?
  /// The tooltip of the part when it is not ``help``, or `nil` for ``help``.
  /// The `directory` module gives the path as the path chip of the kit writes
  /// it: the whole path, with `~` for the home folder (card ^wjspssv).
  public var tooltip: String?

  /// Makes a part.
  ///
  /// - Parameters:
  ///   - module: The module, or `nil` for literal text.
  ///   - spans: The runs.
  ///   - narrowerSpans: The narrower forms of the runs, from the widest.
  ///   - help: The accessibility value, and the tooltip when there is no
  ///     `tooltip`, or `nil`.
  ///   - tooltip: The tooltip when it is not `help`, or `nil`.
  public init(
    module: StatusLineModuleID?, spans: [StatusLineSpan], narrowerSpans: [[StatusLineSpan]] = [], help: String? = nil,
    tooltip: String? = nil
  ) {
    self.module = module
    self.spans = spans
    self.narrowerSpans = narrowerSpans
    self.help = help
    self.tooltip = tooltip
  }

  /// The plain text of the part.
  public var plainText: String {
    spans.map(\.plainText).joined()
  }
}

/// A rendered status line.
nonisolated public struct StatusLineRendering: Hashable, Sendable {
  /// The parts, in order.
  public var pieces: [StatusLinePiece]

  public init(pieces: [StatusLinePiece]) {
    self.pieces = pieces
  }

  /// The plain text of the line, with no double space.
  public var plainText: String {
    pieces.map(\.plainText).joined()
      .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
  }

  /// The modules that show, in order.
  public var modules: [StatusLineModuleID] {
    pieces.compactMap(\.module)
  }

  /// The tooltip and the accessibility value of a module, or `nil`.
  ///
  /// - Parameter module: The module.
  /// - Returns: The help text of the module, or `nil` when the module does
  ///   not show or has no help text.
  public func help(of module: StatusLineModuleID) -> String? {
    pieces.first { $0.module == module }?.help
  }

  /// The plain text of a module, or `nil` when it does not show.
  public func text(of module: StatusLineModuleID) -> String? {
    pieces.first { $0.module == module }?.plainText
  }
}

/// The data of the status line at one time.
nonisolated public struct StatusLineInput: Hashable, Sendable {
  /// The working folder of the session, or `nil`.
  public var cwd: String?
  /// The home folder that the `directory` module shows as `~`: by default
  /// the real home folder of the user (``UserHomeFolder/path``), not the
  /// container folder of a sandboxed app.
  public var homeFolder: String
  /// The display names of the folders of the working folder, by path. A
  /// folder with no entry shows its name.
  public var displayNames: [String: String]
  /// The git state of the working folder, or `nil` outside a repository.
  public var git: StatusLineGitSnapshot?
  /// The files of the working folder, relative to it, or `nil` before the
  /// probe reads them.
  public var files: [String]?
  /// The title of the session, or `nil`.
  public var sessionTitle: String?
  /// The name of the agent, or `nil`.
  public var agentName: String?
  /// The version of the agent, or `nil`.
  public var agentVersion: String?
  /// The name of the model of the session, or `nil`.
  public var modelName: String?
  /// The tokens in the context window, or `nil` with no `usage` update.
  public var contextUsed: Int?
  /// The size of the context window, or `nil`.
  public var contextSize: Int?
  /// The time of the `time` module.
  public var date: Date
  /// The time zone of the `time` module.
  public var timeZone: TimeZone
  /// Whether the model gets the changes of the folder: the line shows the
  /// sign of ``StatusLineWatchSign/sign(for:)``.
  public var watchState: StatusLineWatchState

  public init(
    cwd: String? = nil, homeFolder: String = UserHomeFolder.path, displayNames: [String: String] = [:],
    git: StatusLineGitSnapshot? = nil,
    files: [String]? = nil, sessionTitle: String? = nil, agentName: String? = nil, agentVersion: String? = nil,
    modelName: String? = nil, contextUsed: Int? = nil, contextSize: Int? = nil, date: Date = Date(),
    timeZone: TimeZone = .current, watchState: StatusLineWatchState = .off
  ) {
    self.cwd = cwd
    self.homeFolder = homeFolder
    self.displayNames = displayNames
    self.git = git
    self.files = files
    self.sessionTitle = sessionTitle
    self.agentName = agentName
    self.agentVersion = agentVersion
    self.modelName = modelName
    self.contextUsed = contextUsed
    self.contextSize = contextSize
    self.date = date
    self.timeZone = timeZone
    self.watchState = watchState
  }
}

/// Renders a status line definition with its data (D194 (e), (f)).
///
/// A module with no value (no git, no code, no usage), and a disabled
/// module, show nothing, and the line has no double space.
nonisolated public enum StatusLineRenderer {
  /// Renders a line.
  ///
  /// - Parameters:
  ///   - definition: The definition.
  ///   - input: The data.
  /// - Returns: The rendered line.
  public static func render(_ definition: StatusLineDefinition, input: StatusLineInput) -> StatusLineRendering {
    let output = definition.format.render { name -> StatusLinePiece? in
      guard let id = StatusLineModuleID(rawValue: name),
        let forms = moduleForms(id, definition: definition, input: input), let spans = forms.first, !spans.isEmpty
      else { return nil }
      return StatusLinePiece(
        module: id, spans: spans, narrowerSpans: Array(forms.dropFirst()), help: id == .directory ? input.cwd : nil,
        tooltip: id == .directory ? input.cwd.map { StatusLineDirectory.tooltip(of: $0, homeFolder: input.homeFolder) } : nil)
    }
    let pieces = StatusLineFormat.normalized(output).map { part -> StatusLinePiece in
      switch part {
      case .literal(let text): StatusLinePiece(module: nil, spans: [.text(text, .plain)])
      case .value(let piece): piece
      }
    }
    return StatusLineRendering(pieces: pieces)
  }

  /// Renders a line at a time: the render of the status line and of the
  /// status bar at each tick of their clock (``StatusLineClock``).
  ///
  /// - Parameters:
  ///   - definition: The definition.
  ///   - input: The data. The function replaces its `date`.
  ///   - date: The time of the `time` module.
  /// - Returns: The rendered line.
  static func render(_ definition: StatusLineDefinition, input: StatusLineInput, at date: Date) -> StatusLineRendering {
    var input = input
    input.date = date
    return render(definition, input: input)
  }

  /// The forms of the runs of one module, from the widest to the narrowest,
  /// or `nil` when it shows nothing. The `directory` module has a form for
  /// each name of the middle of its path. Each other module has one form.
  ///
  /// - Parameters:
  ///   - id: The module.
  ///   - definition: The definition.
  ///   - input: The data.
  /// - Returns: The forms, or `nil`.
  public static func moduleForms(_ id: StatusLineModuleID, definition: StatusLineDefinition, input: StatusLineInput)
    -> [[StatusLineSpan]]?
  {
    guard id == .directory else { return moduleSpans(id, definition: definition, input: input).map { [$0] } }
    return directory(definition.directory, input: input)
  }

  /// The runs of one module in its widest form, or `nil` when it shows
  /// nothing.
  public static func moduleSpans(_ id: StatusLineModuleID, definition: StatusLineDefinition, input: StatusLineInput)
    -> [StatusLineSpan]?
  {
    switch id {
    case .directory: directory(definition.directory, input: input)?.first
    case .gitBranch: gitBranch(definition.gitBranch, git: input.git)
    case .gitStatus: gitStatus(definition.gitStatus, git: input.git)
    case .gitState: gitState(definition.gitState, git: input.git)
    case .languages: languages(definition.languages, files: input.files)
    case .session: session(definition.session, title: input.sessionTitle, cwd: input.cwd)
    case .agent: agent(definition.agent, input: input)
    case .model: model(definition.model, name: input.modelName)
    case .context: context(definition.context, used: input.contextUsed, size: input.contextSize)
    case .time: time(definition.time, input: input)
    }
  }

  // MARK: - Module format

  /// Renders the format of a module. Literal text takes the style of the
  /// module.
  private static func render(
    _ format: StatusLineFormat, style: StatusLineStyle, references: [String: [StatusLineSpan]]
  ) -> [StatusLineSpan]? {
    let output = format.render { name in references[name].flatMap { $0.isEmpty ? nil : $0 } }
    let hasValue = output.contains { if case .value = $0 { true } else { false } }
    guard hasValue else { return nil }
    return output.flatMap { part -> [StatusLineSpan] in
      switch part {
      case .literal(let text): [.text(text, style)]
      case .value(let spans): spans
      }
    }
  }

  /// A text, cut to a length with a symbol at its end.
  static func truncated(_ text: String, length: Int?, symbol: String) -> String {
    guard let length, length >= 0, text.count > length else { return text }
    return String(text.prefix(length)) + symbol
  }

  // MARK: - Modules

  /// The forms of the runs of the `directory` module, from the whole path.
  private static func directory(_ module: DirectoryModule, input: StatusLineInput) -> [[StatusLineSpan]]? {
    guard !module.disabled, let cwd = input.cwd else { return nil }
    let forms = StatusLineDirectory.forms(
      cwd: cwd, homeFolder: input.homeFolder, repositoryRoot: input.git?.root, module: module,
      displayName: { input.displayNames[$0] })
    let rendered = forms.filter { !$0.isEmpty }.compactMap { parts in
      let path = parts.map { part in
        StatusLineSpan.text(part.text, part.isRepositoryRoot ? module.repoRootStyle : module.style)
      }
      return render(module.format, style: module.style, references: ["path": path])
    }
    return rendered.isEmpty ? nil : rendered
  }

  private static func gitBranch(_ module: GitBranchModule, git: StatusLineGitSnapshot?) -> [StatusLineSpan]? {
    guard !module.disabled, let git else { return nil }
    let name: String
    if let branch = git.branch {
      guard !module.ignoreBranches.contains(branch) else { return nil }
      name = truncated(branch, length: module.truncationLength, symbol: module.truncationSymbol)
    } else if let hash = git.detachedHash, !module.onlyAttached {
      name = hash
    } else {
      return nil
    }
    return render(
      module.format, style: module.style,
      references: [
        "symbol": module.symbol.isEmpty ? [] : [.symbol(module.symbol, module.style)],
        "branch": [.text(name, module.style)],
      ])
  }

  private static func gitStatus(_ module: GitStatusModule, git: StatusLineGitSnapshot?) -> [StatusLineSpan]? {
    guard !module.disabled, let git else { return nil }
    func count(_ format: StatusLineFormat, _ value: Int) -> String? {
      value > 0 ? format.renderText { $0 == "count" ? String(value) : nil }.nonEmpty : nil
    }
    let counts = git.counts
    let parts: [(String, String?)] = [
      ("conflicted", count(module.conflicted, counts.conflicted)),
      ("stashed", count(module.stashed, git.stashed)),
      ("deleted", count(module.deleted, counts.deleted)),
      ("renamed", count(module.renamed, counts.renamed)),
      ("staged", count(module.staged, counts.staged)),
      ("modified", count(module.modified, counts.modified)),
      ("untracked", count(module.untracked, counts.untracked)),
    ]
    var references: [String: [StatusLineSpan]] = [:]
    for (name, text) in parts {
      if let text { references[name] = [.text(text, module.style)] }
    }
    let all = parts.compactMap(\.1).joined()
    if !all.isEmpty { references["all_status"] = [.text(all, module.style)] }
    if let aheadBehind = aheadBehind(module, ahead: git.ahead, behind: git.behind) {
      references["ahead_behind"] = [.text(aheadBehind, module.style)]
    }
    return render(module.format, style: module.style, references: references)
  }

  private static func aheadBehind(_ module: GitStatusModule, ahead: Int?, behind: Int?) -> String? {
    guard let ahead, let behind else { return nil }
    let text: String
    if ahead > 0, behind > 0 {
      text = module.diverged.renderText { ["ahead_count": String(ahead), "behind_count": String(behind)][$0] }
    } else if ahead > 0 {
      text = module.ahead.renderText { $0 == "count" ? String(ahead) : nil }
    } else if behind > 0 {
      text = module.behind.renderText { $0 == "count" ? String(behind) : nil }
    } else {
      text = module.upToDate.renderText { _ in nil }
    }
    return text.nonEmpty
  }

  private static func gitState(_ module: GitStateModule, git: StatusLineGitSnapshot?) -> [StatusLineSpan]? {
    guard !module.disabled, let state = git?.state else { return nil }
    let label =
      switch state {
      case .rebase: module.rebase
      case .merge: module.merge
      case .revert: module.revert
      case .cherryPick: module.cherryPick
      case .bisect: module.bisect
      case .am: module.am
      case .amOrRebase: module.amOrRebase
      }
    var references: [String: [StatusLineSpan]] = ["state": [.text(label, module.style)]]
    if let progress = git?.progress {
      references["progress_current"] = [.text(String(progress.current), module.style)]
      references["progress_total"] = [.text(String(progress.total), module.style)]
    }
    return render(module.format, style: module.style, references: references)
  }

  private static func languages(_ module: LanguagesModule, files: [String]?) -> [StatusLineSpan]? {
    guard !module.disabled, let files else { return nil }
    let found = StatusLineLanguageDetector.languages(of: files, module: module)
    guard !found.isEmpty else { return nil }
    var symbols: [StatusLineSpan] = []
    for (index, language) in found.enumerated() {
      if index > 0 { symbols.append(.text(" ", module.style)) }
      symbols.append(.symbol(language.symbol, module.style))
    }
    return render(module.format, style: module.style, references: ["symbols": symbols])
  }

  private static func session(_ module: SessionModule, title: String?, cwd: String?) -> [StatusLineSpan]? {
    guard !module.disabled, let title, !repeatsFolder(title: title, cwd: cwd) else { return nil }
    let text = truncated(title, length: module.truncationLength, symbol: "…")
    return render(module.format, style: module.style, references: ["title": [.text(text, module.style)]])
  }

  private static func agent(_ module: AgentModule, input: StatusLineInput) -> [StatusLineSpan]? {
    guard !module.disabled, let name = input.agentName, !name.isEmpty else { return nil }
    var references: [String: [StatusLineSpan]] = ["name": [.text(name, module.style)]]
    if let version = input.agentVersion, !version.isEmpty {
      references["version"] = [.text(version, module.style)]
    }
    return render(module.format, style: module.style, references: references)
  }

  private static func model(_ module: ModelModule, name: String?) -> [StatusLineSpan]? {
    guard !module.disabled, let name, !name.isEmpty else { return nil }
    return render(
      module.format, style: module.style,
      references: [
        "symbol": module.symbol.isEmpty ? [] : [.symbol(module.symbol, module.style)],
        "name": [.text(name, module.style)],
      ])
  }

  /// Tells if a session title says nothing new: it is empty, or it is the
  /// name of the last folder of the working folder, as the title that a host
  /// makes from the folder (the user, 2026-11-16: no session name twice).
  ///
  /// - Parameters:
  ///   - title: The title of the session.
  ///   - cwd: The working folder, or `nil`.
  /// - Returns: `true` when the line shows no session text.
  static func repeatsFolder(title: String, cwd: String?) -> Bool {
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return true }
    guard let name = cwd?.split(separator: "/").last else { return false }
    return trimmed.compare(String(name), options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
  }

  /// The percentage of a context window, rounded.
  static func percentage(used: Int, size: Int) -> Int {
    Int((Double(used) * 100 / Double(size)).rounded())
  }

  /// The style of the `context` module at a percentage: the style of the
  /// first threshold whose `below` is more than the percentage, or the
  /// style of the module when no threshold applies.
  ///
  /// - Parameters:
  ///   - module: The options of the module.
  ///   - percentage: The used percentage of the context window.
  /// - Returns: The style of the text of the module. The gauge has the
  ///   style of the module (``ContextModule/style``), so the thresholds do
  ///   not change its arc (the user, 2026-12-08).
  static func contextStyle(_ module: ContextModule, percentage: Int) -> StatusLineStyle {
    module.thresholds.first { percentage < $0.below }?.style ?? module.style
  }

  /// The runs of the `context` module. Before the first `usage` update, and
  /// for a context window of size 0, only `$gauge` has a value: an empty
  /// gauge with no percentage, so that the gauge always shows (the user,
  /// 2026-12-01: "on by default") and shows no number that is not known
  /// (the user, 2026-12-03). A format with no `$gauge` then shows nothing.
  private static func context(_ module: ContextModule, used: Int?, size: Int?) -> [StatusLineSpan]? {
    guard !module.disabled else { return nil }
    guard let used, let size, size > 0 else {
      guard module.format.references.contains("gauge") else { return nil }
      let style = contextStyle(module, percentage: 0)
      return render(
        module.format, style: style,
        references: [
          "gauge": [.unknownUseGauge(module.style)], "percentage": [],
        ])
    }
    let percentage = percentage(used: used, size: size)
    let style = contextStyle(module, percentage: percentage)
    let width = max(0, module.barWidth)
    let filled = min(width, Int((Double(min(used, size)) * Double(width) / Double(size)).rounded()))
    let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: width - filled)
    return render(
      module.format, style: style,
      references: [
        "symbol": module.symbol.isEmpty ? [] : [.symbol(module.symbol, style)],
        "percentage": [.text(String(percentage), style)],
        "used": [.text(String(used), style)],
        "size": [.text(String(size), style)],
        "bar": [.text(bar, style)],
        "gauge": [.gauge(used: used, size: size, module.style)],
      ])
  }

  private static func time(_ module: TimeModule, input: StatusLineInput) -> [StatusLineSpan]? {
    guard !module.disabled else { return nil }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = input.timeZone
    formatter.dateFormat = module.timeFormat
    let text = formatter.string(from: input.date)
    guard !text.isEmpty else { return nil }
    return render(module.format, style: module.style, references: ["time": [.text(text, module.style)]])
  }
}

nonisolated extension String {
  /// The text, or `nil` when it is empty.
  fileprivate var nonEmpty: String? {
    isEmpty ? nil : self
  }
}
