---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9ct143pdsjypr9twhen8yp2
  text: |-
    Lane ek-pin (worktree AgentViewKit-editorkit-pin, EditorKit pin 3846c60d), 2026-12-09. Full hosted run: 1165 tests, 5 failed. Each failure is a test whose result changes by sendKey through the application (the window is now key).

    TESTS THAT RELIED ON THE SKIP (fixed in this lane):
    - ElicitationNumberFieldEditingHostedTests.aFractionInAnIntegerFieldCommitsItsWholePart (:93) and ElicitationFieldErrorsHostedTests.aCommittedNumberAboveTheMaximumShowsItsError (:224). Both used Esc as a commit. Through the application, Esc is Cancel Edit (EditorKit EditSession contract; also the source doc of ElicitationNumberField): it puts back the focus-in text ("3", the default). Fix: the commit under test is a focus loss (SingleLineFieldChecks.typeAndLeaveByFocusLoss, now with replacingAllText).
    - Done before the run, by reading: HostedFocusTests (2 tests) assert no focus after a key, so they use sendKeyToWindow. ToolCallOpenSessionHostedTests calls sendKey with no .hostedSerially: the suite now has it. SessionListNewSessionHostedTests: the local NSApp.sendEvent workaround (pressCommandN) is gone; the tests use sendKey("n", modifiers: .command). All pass.

    BLOCKER (true conflict, NOT fixed): three EditorKitPromptEditorHostedTests fail because in the real key path Esc in the composer is Cancel Edit of the editor, not the Cancel of the composer:
    - escapeStopsTheRunningTurnAndKeepsTheDraft (:233-239): no session/cancel; composer.plainText and editor.string are "" (the value the edit started from).
    - escapeWithNothingToCancelGoesOnToTheDrillOutAndKeepsTheDraft (:263, :265): the nav.drillOut stand-in did not run; editor.string is "".
    - escapeAfterAHookedSendKeepsTheNewDraftAndNeverTheSentPrompt (:293): editor.string is "first", the SENT prompt.
    Cause: the composer EditorView has .onEditorCommit (3f33be45, for Return/Command-Return), so it edits in place (EditorKit EditorView.swift:454 editsInPlace = isOneLineField || commitReceiver != nil). EditorKit contract (EditSession.swift:7-19, EditorEditCommands.swift:15-21): in an in-place edit, CUA Esc is Cancel Edit at the editor's own scope; it puts back the start value and drills out; the edit.cancel of an enclosing surface gets Esc only when no edit is open. AgentViewKit contract (EditorKitPromptEditor.swift:178-183, "The editor edits no value in place, so its own Cancel Edit is unavailable"): Esc stops the turn, or drills out, and the draft stays. The comment is stale since 3f33be45. With the old window-only sendKey the tests passed (the window was not key); in the app the window is key, so a user who presses Esc in the composer loses the draft and the turn does not stop.
    Why not fixed here: the composer needs the in-place edit for Return (with no open edit, Return is Insert New Line and never goes past the editor), and EditorView has no public seam for a host to bind Esc before Cancel Edit (the host key layer, hostKeyRegistry, is set only by SingleLineField's FieldHostCommand). The two contracts cannot both hold with the current API. A person must decide: an EditorKit seam (a host Cancel for an in-place EditorView, or a commit receiver with no Cancel Edit), or a change of the composer contract (Esc = Cancel Edit). The three tests are unchanged and fail. #stuck
  timestamp: 2026-12-09T07:07:04.694493+00:00
- actor: claude-code
  id: 01m9cxrkgpjpvq9z6wbyk6mk99
  text: 'Blocker resolved by EditorKit c1dd166d (^gvaw429, EditorEditStyle.draft). Commit 2045f61b (worktree AgentViewKit-editorkit-pin, on origin/main 08ebd93d, not pushed): the composer EditorView has .editorEditStyle(.draft); the stale comment at EditorKitPromptEditor.swift is corrected; new hosted test aFocusLossSendsNothingAndKeepsTheDraft (a focus loss sends nothing, the draft stays; then Return sends once). No Vim test: no hosted suite has a Vim bed. Runs on c1dd166d: filtered composer suites 72/72 pass (the 3 Esc tests pass); FULL hosted 1167 tests in 178 suites pass (5 known issues), no mount conflict; FULL unit 2720 (2662 + 58) pass.'
  timestamp: 2026-12-09T08:12:19.862450+00:00
position_column: done
position_ordinal: ffffffffff9e80
title: Hosted tests that send keys go through the key router (EditorKit ^9tdej3j)
---
Found by AgentViewKit (2026-12-09): EditorKit's `HostedViewHarness.sendKey` used `window.sendEvent`, which SKIPS the `.commandKeyRouting()` monitor, so a hosted test of a key route may not test the router. EditorKit ^9tdej3j makes `sendKey` take the real app path (`NSApp.sendEvent`) by default, with a named direct-window form. At that EditorKit pin: run every AgentViewKit hosted suite that calls `sendKey` (grep IntegrationTests) once; for each test whose result changes, decide: a real routing bug in the kit (fix it) or a test that relied on the skip (fix the test); record each on this card. Then remove the local `NSApp.sendEvent` workarounds (SessionListNewSessionHostedTests) for the shared form. #test