---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9hmggfw9fxzmp454w9pdsf9
  text: 'Found in the ^r35tfdm implement step. Two more tooltips are not in the list of this card: `help(Text(verbatim:))` in Sources/AgentViewKit/StatusLine/StatusBarItems.swift (`statusBarItemHelp`) and `.help(content.title)` in Sources/AgentViewKit/Items/ErrorView.swift. The new audit test Tests/AgentViewKitTests/Commands/KeyEntryPointAuditTests.swift lists each tooltip as an exception that names this card. When you remove a tooltip, remove its entry from `KeyEntryPointAudit.allowList` (or lower its count). Else the audit test fails.'
  timestamp: 2026-12-11T04:06:49.596376+00:00
- actor: claude-code
  id: 01m9hx95zv77k5xk5a8p8m5npz
  text: |-
    D number check (implement step). I read TestudoApp/features/decisions.md (D1 to D255) and TestudoApp/ARCHITECTURE.md. I did not find a decision that states "no help text in the UI" for the whole UI. These decisions are near it:
    - D227 (f): "No help text" for the inspector panes only.
    - D226 (d): the first model choice shows its progress "with no help text".
    These decisions ask for a tooltip, so the new rule changes them. A person must record the new rule as a decision that changes them:
    - D211 (e): the full POSIX path of the `directory` module is "the help text and the accessibility value of the module".
    - D228: "A hover on the gauge shows a plain text tooltip "<used> of <size> tokens (<percent>%)"".
    - D201 (b) and D206 (2): help text on the session indicators and on the sidebar rows (TestudoApp, not this kit).
    I go on with the work as the card tells. The data of D211 (e) stays as the accessibility value. The data of D228 goes to the accessibility hint of the gauge item.
  timestamp: 2026-12-11T06:40:06.651966+00:00
- actor: claude-code
  id: 01m9hx9gcz9debqe32wb0xv78y
  text: |-
    Research (implement step). `grep "help(" Sources` on main ed8ad132 finds 22 tooltips in 18 files (StatusLineView.swift line `.statusLineAccessibilityValue(rendering.help(of:))` is the renderer API, not a tooltip). 21 go; the multiple-choice checkbox in ElicitationFieldViews.swift stays (see below).
    Facts:
    - On macOS, SwiftUI `.help(_:)` also sets the AX help (the accessibility hint). So an AX read cannot tell a tooltip from `.accessibilityHint`. A test that the AX help is empty proves that the tooltip is gone. A test that the hint has the data proves that the data stays.
    - SwiftUI registers no tooltip in AppKit: `NSView.toolTip` of each view is nil, and `NSToolTipManager` has no tooltip for the hosting view, also with `.help`. So a hosted `toolTip` check is not practical. The tests read the AX help.
    - The truncated titles (terminal command, working folder, error message, participants line) keep their full text in their accessibility label.
    Plan per tooltip:
    - StatusBar.swift symbol: remove. Remove `StatusBar.Message.symbolHelp` (no other user in the workspace). The label of a notice banner already reads the severity.
    - ConfigOptionsView.swift, ConfigCategoryChoice.swift: the description of the option moves to the accessibility hint.
    - AttachmentChips.swift: "The prompt does not send it" moves to the hint of the Not accepted mark.
    - StatusLineView.swift (module and watch sign): remove; the text stays the accessibility value.
    - StatusBarItems.swift: the token totals move to the hint of the context item.
    - OutputChrome.swift (2), TerminalView.swift (2), TaskListView.swift, StateBanner.swift (2), RowHeader.swift, SessionMessageView.swift: remove; the label has the data.
    - UsageRingView.swift: remove; the hint already has the data.
    - StatusCaption.swift (StatusSymbol): the detail moves to the hint; a status with no detail has no hint.
    - MessageActions.swift: the disabled reason moves to the hint.
    - ErrorView.swift: remove; the open details show the whole message as content.
    - AttachmentView.swift: "Show in the inspector" becomes the hint "Shows the file in the inspector."
  timestamp: 2026-12-11T06:40:17.311599+00:00
- actor: claude-code
  id: 01m9hx9nhc73x1bvd5eq8zyx86
  text: 'Not removed on purpose: `.help(Self.tooltip(of: choice))` on the checkbox of a multiple-choice option in Sources/AgentViewKit/Elicitation/ElicitationFieldViews.swift (`ElicitationMultiChoiceField`). Its data (the description of the option) must become a second line through EditorKit''s `ToggleField(description:)`. That needs a new EditorKit pin, and the pin is blocked now. Card ^wpvq9v2 (2) removes this tooltip.'
  timestamp: 2026-12-11T06:40:22.572835+00:00
- actor: claude-code
  id: 01m9hys3zrmedm8jmnv889yjpw
  text: |-
    For ^r35tfdm (KeyEntryPointAuditTests is on branch wip/r35tfdm-press-audit, not on main). When you rebase, remove the `help` allow entry of each file below. 21 tooltips are gone from 18 files:
    - Sources/AgentViewKitStyle/Status/StatusBar.swift (1)
    - Sources/AgentViewKit/Config/ConfigOptionsView.swift (1)
    - Sources/AgentViewKit/Config/ConfigCategoryChoice.swift (1)
    - Sources/AgentViewKit/Input/AttachmentChips.swift (1)
    - Sources/AgentViewKit/StatusLine/StatusLineView.swift (1, `help(Text(verbatim:))` in `statusLineHelp`; the function is gone)
    - Sources/AgentViewKit/StatusLine/StatusBarItems.swift (1, `statusBarItemHelp`; the function is gone)
    - Sources/AgentViewKit/Content/OutputChrome.swift (2)
    - Sources/AgentViewKit/Terminal/TerminalView.swift (2)
    - Sources/AgentViewKit/Status/TaskListView.swift (1)
    - Sources/AgentViewKit/Status/UsageRingView.swift (1)
    - Sources/AgentViewKit/Status/StateBanner.swift (2)
    - Sources/AgentViewKit/Items/StatusCaption.swift (1)
    - Sources/AgentViewKit/Items/RowHeader.swift (1)
    - Sources/AgentViewKit/Items/MessageActions.swift (1)
    - Sources/AgentViewKit/Items/ErrorView.swift (1)
    - Sources/AgentViewKit/Items/SessionMessageView.swift (1)
    - Sources/AgentViewKit/Attachments/AttachmentView.swift (1)
    One stays: Sources/AgentViewKit/Elicitation/ElicitationFieldViews.swift (1, the multiple-choice checkbox; ^wpvq9v2 removes it). Keep its allow entry with count 1.
  timestamp: 2026-12-11T07:06:17.464047+00:00
- actor: claude-code
  id: 01m9hysbam6kvx6aq5rny0r6gv
  text: |-
    Implementation notes.
    - New helper: `View.accessibilityHint(ifAny:)` (package access, Sources/AgentViewKitStyle/Accessibility/OptionalAccessibilityHint.swift). It replaces the private `AccessibilityHint` modifier of StatusBarActionStyle.swift. ARCHITECTURE.md needs (and has) a sentence: the kit sets no `.help`; the one tooltip that stays is the elicitation checkbox.
    - Removed public API: `StatusBar.Message.symbolHelp` and its init parameter (only AgentViewKit used it in the workspace). Renamed internal API: `ConfigOptionFields.tooltip(of:)` -> `hint(of:)` (now the description only), `StatusBarItems.helpText(for:usage:locale:)` -> `hint(for:usage:locale:)`. Added `ErrorView.messageIdentifier` and `ErrorView.Content.message`.
    - Discovery: with no `.help`, the AX frame of a plan step became the union of its parts (5 pt wider on each side), and RowStatusColumnTests/anEntryOfAPlanHasTheEdgesOfTheOtherRows failed. `.contentShape(.accessibility, Rectangle())` on PlanEntryRow gives the frame of the header line again.
    - Discovery: a `.help` on a child of `.accessibilityElement(children: .ignore)` (error title, plan step, state line item) puts no text in the AX help. No test can see those three tooltips; I removed three tests that could not fail.
    - Tests that passed before the change too, because `.help` also writes the AX help: the hint of a status detail, of the disabled reason of a message button, of the context item and of UsageRingView. They guard the data, not the removal.
    - Not changed, for other owners: EditorKit's `EditorStatusLabel` (ConnectionRow) and its button tooltips (title of an icon-only button) still show tooltips. That is EditorKit work.
    - ModelChangeNoticeView: the severity "Information" was only in the tooltip of its symbol. The symbol shows it; VoiceOver reads only the title. The label stays as it was (rule: keep every label).
    - Localizable.xcstrings: removed "Show in the inspector" and "The agent does not accept this kind of file. The prompt does not send it."; added "Shows the file in the inspector." and "The prompt does not send this file."; 9 translator comments of the watch sign now say "VoiceOver value", not "tooltip".
  timestamp: 2026-12-11T07:06:24.980413+00:00
- actor: claude-code
  id: 01m9hysnrwwjb6f5vapv8h5nkb
  text: |-
    ### implement — changed
    - evidence: D number: none found. TestudoApp decisions.md has no global "no help text in the UI" decision. D227 (f) (inspectors) and D226 (d) are near it. D211 (e) and D228 ask for a tooltip and need a new decision. Per tooltip: StatusBar.swift removed (symbolHelp API gone; the notice label reads the severity); ConfigOptionsView.swift + ConfigCategoryChoice.swift -> hint (description); AttachmentChips.swift -> hint "The prompt does not send this file."; StatusLineView.swift module + sign removed (data stays the AX value); StatusBarItems.swift -> hint (token totals); OutputChrome.swift x2 removed; TerminalView.swift x2 removed; TaskListView.swift removed (+ accessibility content shape keeps the frame); UsageRingView.swift removed (hint was already there); StateBanner.swift x2 removed; StatusCaption.swift (StatusSymbol) -> hint (detail only); RowHeader.swift removed; MessageActions.swift -> hint (disabled reason); ErrorView.swift removed + whole message as content in the open details; SessionMessageView.swift removed; AttachmentView.swift -> hint "Shows the file in the inspector.". Kept: ElicitationFieldViews.swift checkbox (^wpvq9v2). Files: 32 Sources/Tests/Docs files modified, 4 new (Sources/AgentViewKitStyle/Accessibility/OptionalAccessibilityHint.swift, Tests/AgentViewKitTests/Accessibility/NoTooltipTests.swift, Tests/AgentViewKitTests/Config/ConfigOptionHintTests.swift, Tests/AgentViewKitTests/Helpers/ControlProbe+Hints.swift), ARCHITECTURE.md, Docs/decisions/connection-states.md, Localizable.xcstrings (2 keys removed, 2 added, 9 comments). Tests: RED seen (18 issues before the change; hosted cwd test RED with `.help(cwd)` put back). Builds: `swift build --build-tests` and `--package-path IntegrationTests` exit 0, no warnings. Filtered results: unit 1518 tests in 194 suites + 61 in 13 suites (AgentViewKitStyleTests) pass; hosted 475 tests in 74 suites pass. Hosted suites changed: StatusBarTests (aMessageKeepsItsAccessibilityLabel), TerminalViewHostedTests (theWorkingDirectoryHasNoTooltip). No commit, no push, no remote run.
    - next: /review
  timestamp: 2026-12-11T07:06:35.676845+00:00
- actor: claude-code
  id: 01m9hyvwpjk1xe8chzq5ea2530
  text: |-
    ### scope correction (coordinator swissarmyhammer-f0 and testudoapp-a4, 2026-12-11)
    - There is NO user rule "no tooltips on controls". The user's rule is "no help text in the UI": a sentence that tells a person what to do. Whether a tooltip that only shows a control's title is help text is an OPEN question with the user (/tmp/sah-shared/FOR-THE-USER.md ~line 265).
    - Recorded TestudoApp decisions that USE tooltips: D169 (a tooltip is catalog text), D176 (EditorButton's tooltip with its key; the caption as tooltip when an icon hides its caption), D177 (Pin Pane as the Pin button's tooltip), D207 (indicator help on hover), D211 (e) (the folder path), D212 (the recap as hover text of Pinned/Recent/Archived rows and the tab), D228 (the gauge totals).
    - New scope: remove NO tooltip that a D row names. Remove a tooltip only if (a) it is a sentence that tells a person what to do, or (b) it only repeats the control's title or label (HIG: "avoid repeating a control's name in its tooltip"). Add no tooltip that says what to do. Map each of the 21 tooltips to a D row or to (a)/(b) on this card before you change it.
    - The first implement step removed all 21. That work goes to branch wip/zs51pw4-all-tooltips (not main) after its full run.
  timestamp: 2026-12-11T07:07:48.306607+00:00
- actor: claude-code
  id: 01m9jh1nt6qjefc4kym8wz9nzn
  text: 'Parked: the removal of all 21 tooltips is commit aea43feb on branch wip/zs51pw4-all-tooltips (pushed, not for main; filtered runs only, no full run). main has no change of it. Waits for the user''s answer to the tooltip question (FOR-THE-USER.md, 2026-12-11 01:07 item).'
  timestamp: 2026-12-11T12:25:32.230644+00:00
- actor: claude-code
  id: 01m9jh37mt7w6xxebq9bm1n38n
  text: 'Closed as NOT NEEDED. Decision (coordinator, 2026-12-11 06:25 in DECISIONS.md, told to the user, who can overrule): a tooltip that gives a control''s name, or what a recorded decision says, is fine; only a sentence that tells a person what to do is help text. Checked the tooltips on main: they show names, labels, data, option descriptions or a state. None tells a person what to do. main keeps them. Branch wip/zs51pw4-all-tooltips (aea43feb) is not for main.'
  timestamp: 2026-12-11T12:26:23.258284+00:00
position_column: done
position_ordinal: ffffffffffbb80
title: 'No help text in the UI: remove AgentViewKit''s 21 tooltips; show data as content'
---
The user's rule, as relayed by editorkit-29 on 2026-12-10: "no help text in the UI", meaning no tooltips on controls. Data shows as content, or as the VoiceOver hint. Before you start, confirm the D number of this rule in TestudoApp features/decisions.md (or ask testudoapp-a4), and cite it here.
AgentViewKit sets `.help(...)` in 21 places in 18 files (KeyEntryPointAuditTests lists each one, card ^r35tfdm):
StatusBar.swift, ConfigOptionsView.swift, ConfigCategoryChoice.swift, AttachmentChips.swift, StatusLineView.swift, ElicitationFieldViews.swift, TerminalView.swift, OutputChrome.swift, StateBanner.swift, TaskListView.swift, UsageRingView.swift, StatusCaption.swift, SessionMessageView.swift, RowHeader.swift, MessageActions.swift, AttachmentView.swift, ErrorView.swift (`.help(content.title)` on the title of the error row) and StatusBarItems.swift (`help(Text(verbatim:))` in `statusBarItemHelp`).
For each one: remove it. If it carries data that is not shown elsewhere, show that data as content or as the accessibility hint, and keep every accessibility label. A button's binding hint comes from EditorKit's command button, not from the kit.
For each tooltip you remove, remove its `help` entry from the allow list of Tests/AgentViewKitTests/Commands/KeyEntryPointAuditTests.swift (or lower its count).
Start AFTER the lanes buttons (MessageActions, AttachmentChips) and form (ElicitationFieldViews) merge, because their files overlap. Do it with req2770 (strings), since both touch the same files. #hig #strings