---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9g1fd6f8wy0nsd00t1g98fb
  text: |-
    Research (lane thread):
    - Copy role: `AgentKeymap.copyRoleScopes` binds `std.copy` at the thread scope (Copy Thread) and at the transcript scope (Copy Message), both `.offers`. A tool call path today falls to Copy Thread. A role binding's `make` gets only the payload, so one binding per scope; the transcript binding must pick its verb from the item segment of the path.
    - Attachment scope registers its verbs at its own path (`AgentAttachmentRegistration`), so Copy (file URL) can bind `std.copy` there. Request cards: bind at the request-deck scope from the thread registration; no permission or elicitation view change.
    - EditorKit has `StandardRole.quickLook` and `StandardChords.quickLook` (⌘Y) and `quickLookKeys` (⌘Y + Space). No QLPreviewPanel helper in EditorKit; SnapshotViewKit `TimelineQuickLook` is the binding pattern. The card wants ⌘Y only.
    - `CommandTitle.templated` gives a changeable title (Expand All / Collapse All).
    - Error row height: `TranscriptRowContent` gives `.error(detail:)` only when the entry has no data; the chrome rule is `card(rowHeader, detail)`. A disclosure changes that rule.
    - Save of many files: `AttachmentPresenter` queues one fileExporter panel per file; SwiftUI `fileExporter(isPresented:documents:...)` gives one folder panel.
    - Open/Share failure: `AttachmentPresenter.open`/`share` log and return false; `AgentAttachmentVerb.action` ignores the result.
  timestamp: 2026-12-10T13:14:56.079474+00:00
- actor: claude-code
  id: 01m9g3ewgv3mx1nsjjgfcfb5e3
  text: |-
    Implementation landed in the worktree (not committed yet; unit run waits for the coordinator's "go"). Local `/tmp/sah-build swift build --build-tests`: exit 0, no warning of the kit.
    - Commands added: agent.copyToolCall "Copy Tool Call", agent.copyRequest "Copy Request" (permission + elicitation card), agent.copySessionTitle "Copy Session Title" (crumb), agent.toggleErrorDetails "Show Details"/"Hide Details", agent.quickLookAttachment "Quick Look" (⌘Y via std.quickLook; Space stays Press), agent.copyAttachment "Copy" (file URLs, via std.copy).
    - Edit > Copy: `AgentKeymap.copyRoleVerbs` + `AgentCopyRole` pick the verb of the innermost item of the path. `AgentCommand` now reads its item from the path segments, not @FromTarget (a command made inside another command gets no @FromTarget resolution).
    - Titles: Find Next, Find Previous, Move Focus to Composer, Expand All/Collapse All (templated by state), Save…, Share…. Previous before Next in the View menu and the message context menu. Find keeps Next before Previous (HIG Find submenu order).
    - Save of many files: one folder panel (`fileExporter(documents:)` on a background view). Open/Share failure: `AttachmentPresenter.failure` → alert at the scope.
    - Error row: title = message, code + JSON behind the disclosure; chrome `.collapsedError` (header only) when closed, measured when open.
    - Drag out: `.attachmentDragSource` on AttachmentChip, AttachmentView, ImageView, ToolCallLocationChips (NSItemProvider of the NSURL).
    - Dead end: the worktree has no Package.resolved (gitignored); a build with no pins resolves mismatched mains and FoundationModelsACPAgent fails. Copied the main checkout's Package.resolved (not committed).
  timestamp: 2026-12-10T13:49:36.155196+00:00
- actor: claude-code
  id: 01m9g7mjw2jwzdd10sn9nf4bcx
  text: |-
    ### test — green
    - evidence: remote `swift test` (re-run after go): 2728 tests in 333 suites passed, 61 tests in 13 suites passed, exit 0. First run had 21 issues: 20 stale expectations in older tests (context menu lists, menu design sets, verb count, web-URL verbs) and 1 real (the error status symbol merged into a header button; the header is no button now, a chevron button in the action column runs Show Details).
    - commit: 9e299173 on worktree-agent-ade77d31c7260019b.
    - next: hosted run, waiting for the coordinator's go. IntegrationTests/Package.resolved copied from AgentViewKit-screenshot-deps with FolderWatch 7239247 (gitignored, not committed).
  timestamp: 2026-12-10T15:02:37.186865+00:00
- actor: claude-code
  id: 01m9gd0vek57mn78777qb5pzrm
  text: |-
    ### test — green (hosted)
    - evidence: SAH_REMOTE_WINDOW=1 swift test --package-path IntegrationTests --filter 'SessionEntryRowsHostedTests|AttachmentSelectionCommandsHostedTests|ThreadStandardKeysHostedTests|TranscriptSearchStepHostedTests|AgentCommandDeclinedKeyHostedTests': 31 tests in 5 suites passed, exit 0. The new hosted tests ran and passed: commandYAtAChipQuickLooksItsFile, editCopyAtAChipCopiesItsFile, aFailedPromptShowsAnErrorRowWithTheMessageFirst, anAppendedErrorHidesItsDataUntilThePersonOpensTheDetails, aPressOnTheDisclosureShowsTheCodeAndTheData. No failure from load.
    - commit: 9e299173 (not rebased onto main d6ccdea3, per the coordinator).
    - next: /review.
  timestamp: 2026-12-10T16:36:42.067609+00:00
- actor: claude-code
  id: 01m9ge149syer9xhmkbcv9gkf9
  text: |-
    Review notes fixed in ccd82853 (local `/tmp/sah-build swift build --build-tests` exit 0, no warning):
    1. Attachment Copy writes to `\.pasteboard`: AgentAttachmentScope reads it, `AgentAttachmentMount.write(_:to:presenter:)` sets `presenter.pasteboard`. Tests: AttachmentPresenterTests.theMountGivesThePasteboardOfTheEnvironmentToThePresenter (unit), AttachmentCopyHostedTests.editCopyAtAChipWritesToThePasteboardOfTheEnvironment (hosted, new).
    2. SystemQuickLookPanel is an NSResponder controller (accepts/begin/endPreviewPanelControl; the overrides are nonisolated with MainActor.assumeIsolated); `install(after:)` puts it after the window in the chain once; end of control clears the urls. ⌘Y on other files shows them (reload), on the same files closes; `scopeDidGoAway()` on onDisappear closes the panel of its own files only. Tests: QuickLookPanelTests (seam with plain responders) and AttachmentPresenterTests.
    3. `Pasteboard.copyURLs(_:)` default in a protocol extension: the URLs as text, one per line (template url-list). Test: PasteboardDefaultTests.
    4. Docs: ThreadUnavailable, AgentItemScope, ARCHITECTURE.md, README.md. Strings: "No session is selected in the path bar.", "The agent sent an error".
    Next: one remote sequence, unit run then hosted run (filter + AttachmentCopyHostedTests), waiting for go.
  timestamp: 2026-12-10T16:54:19.705338+00:00
- actor: claude-code
  id: 01m9gjf9wwvpmtzsb2483xw3h8
  text: |-
    ### test — green (after rebase onto de6ac9dc)
    - rebase: 70e0653c (feature) + 744eabfa (review fixes) on de6ac9dc. Conflicts kept both sides: AgentCommands (Leave Composer + Move Focus to Composer; the `definition(of:for:key:)` of main with my templated title), AgentCommandTarget (leaveComposer/sendNow + toggleErrorDetails), placement doc table, ARCHITECTURE keys paragraph (main's composer paragraph kept), README (main's composer sentence kept), verbCount 33 (main 29 + 4), string catalog (main's, then my keys).
    - pins: main's code needs EditorKit `takesReturnInFields` (55a4e078); the editorkit pin in Package.resolved and IntegrationTests/Package.resolved is now 59eeb11f (gitignored, not committed).
    - evidence: local `/tmp/sah-build swift build --build-tests` exit 0 for the root and for IntegrationTests; remote unit run 2769 tests in 337 suites passed + 61 in 13, exit 0; hosted (SAH_REMOTE_WINDOW=1, filter + AttachmentCopyHostedTests) 32 tests in 6 suites passed, exit 0. No failure from load.
  timestamp: 2026-12-10T18:11:58.492061+00:00
position_column: done
position_ordinal: ffffffffffae80
title: 'Thread and attachment commands: Copy follows the focus, Save… and Share…, drag out, Quick Look, plain error rows (HIG review 3.3)'
---
HIG review 3.3, checked against the HIG text (higcheck 2026-12-10). Commands first:
- Copy (⌘C): with an item focused (a tool call, card, chip or crumb), copy that item. Copy Thread stays its own command (AgentKeymap.swift:186-188, AgentCommandScope.swift:285-291). HIG The menu bar: Copy "Duplicates the selected data".
- Save… (⇧⌘S is correct per HIG Keyboards) and Share…: these open a panel, so their titles get an ellipsis. Saving many files uses one folder panel (AgentAttachmentCommands.swift:63-67, :94-101).
- Drag out: file chips and images drag as file URLs (no draggable today; HIG Drag and drop).
- Quick Look (`std.quickLook`), bound to ⌘Y, not Space (Space runs Press).
- Error rows: the plain message first, and the code and the JSON behind a disclosure (ErrorView.swift:73-77, :105-109). HIG Alerts avoids "Error 329347 occurred".
- Low: Apple-style titles ("Expand or Collapse All", "Find Next Hit", "Focus Composer"), Previous before Next (AgentCommands.swift:184-196, AgentCommandPlacement.swift:301-304). A failed Open or Share is only logged (AttachmentFileService.swift:120-124, :134-139): show it.
#hig #commands