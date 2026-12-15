---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9g2w53cn2sq6wvgqv9bncjd
  text: |-
    Research (composer lane):
    - Pinned EditorKit dd619bb5 and FolderWatch 7239247 in the gitignored Package.resolved (root and IntegrationTests).
    - bindDefaultAction(takesReturnInFields: true) binds Return AND ⌘Return to std.defaultAction at the scope; the field's Return (edit.commit, edit.insertNewline) and ⌘Return (edit.submitNow) yield to the role while it is available. In one keymap layer the first eligible binding wins, and a role binding is eligible while the scope binds the role. So ⌘Return goes to Send Message unless a ⌘Return binding to Send Now comes first.
    - Slot order at a path is fixed by EditorKit: the mount, then the default action slot, then contributions. So `.defaultActionCommand` + a contribution of Send Now gives the role first (wrong). Resolution: ONE mount at the scope that the editor sits in writes, in this order: the Send Now definition with ⌘Return, then bindDefaultAction(Send Message, takesReturnInFields: true). Send Now is available only while a turn runs, so ⌘Return falls through to the role (Send Message) when no turn runs.
    - The scope the editor sits in: agentControl:prompt-editor (thread, no host scope), the host scope (TestudoApp `composerCommandScope()` = thread/composer, which mounts nothing), or, with no agent scope, a new root scope `agentComposer` with its own AgentCommandTarget (only Send Message, Send Now, Stop).
    - Esc: the thread binds Esc to Stop. In the composer Esc must stay the text Esc (D137 (d)/(i); TestudoApp agentviewkit.md: "In the composer, Esc is nav.drillOut and keeps the draft"). The composer mount binds Esc to nav.drillOut at its scope, with a `when` that skips a focus in a nested control scope (the Send and Stop buttons of the accessory in a host scope), so Esc there goes on to Stop.
    - The editor's commit stream is late (EditorKitPromptEditor.didCommit), and the old send pushed the model text first. The command path keeps that: the editor gives the composer its live text and a push/pull link, so availability and the send read the newest text.
    - Not in scope, found: DefaultPromptAccessory's Stop button calls session.startCancel directly (a direct path, not the Stop command). New card to follow.
  timestamp: 2026-12-10T13:39:22.348561+00:00
- actor: claude-code
  id: 01m9g49sv4krr6mnrx8kbkthhg
  text: |-
    Implementation landed (not committed; no test run yet). The root package and IntegrationTests build clean locally (/tmp/sah-build swift build --build-tests).
    - New verb agent.sendNow ("Send Now", group compose, Session menu after Send Message): available while a turn runs and the draft is not empty; runs the same send.
    - AgentKeymap: the thread scope no longer binds ⌘↩ to agent.send.
    - New ComposerCommandRegistration (Commands/ComposerCommands.swift): at the scope of the editor, in this order: Send Now with ⌘↩ (every keymap mode), Stop with ⌘., Esc → nav.drillOut (`when` skips a focus in a nested agentControl scope, source agent.cancel), then bindDefaultAction(agent.send, takesReturnInFields: true). Follows groupsOff and target.registers (no Stop for a read-only session).
    - ComposerCommandProbe mounts it (AgentScopeMount) at commandScopePath of the editor. With no agent scope, PromptInputView adds its own `agentComposer` scope (+ private system if none) and an own AgentCommandTarget.
    - Removed: PromptInputView submitCommand/cancelCommand fallbacks and cancel(); EditorKitPromptEditor onEditorCommit send path (submitAction/submit) and its .cancelCommand. PromptEditorContext closures run the commands. PromptEditorLink gives commands the editor's live text (push before send, pull after).
    - Tests: new SendNowCommandTests, ComposerCommandRegistrationTests, ComposerScopeCommandsTests (unit); hosted: ⌘. stops, Esc does not stop (thread and host scope), Return in a host scope sends, ⌘↩ idle sends. Deleted ComposerEscapeTests and ComposerCommitReasonTests (they tested the removed paths).
    - Docs: ARCHITECTURE.md Keys section (new composer paragraph — architecture change: the composer mounts at a host scope around it), README keys.
  timestamp: 2026-12-10T14:04:18.148979+00:00
- actor: claude-code
  id: 01m9g4hg2rw6zssfeqrrrn2cnf
  text: |-
    Coordinator checks (TestudoApp main e2b3efb4 has no mount at the composer path):
    (1) Path: in an agent scope PromptInputView adds no own scope (the `agentComposer` scope comes only when `agentCommandTarget` is nil), and the editor's control scope yields to a host scope, so in Testudo the commands land at exactly `…/agentThread:<id>/composer`. Unit tests in ComposerScopeCommandsTests pin it: send/sendNow/cancel are at thread/composer, and thread/composer/agentComposer and thread/composer/agentControl:prompt-editor have no definitions.
    (2) Submit hook: Send Message → AgentCommandTarget.send → composer hook submit → PromptInputView.submit(), which still runs `composerSubmitHook` first (unchanged code). Unit test: perform(agent.send) at thread/composer with `.onComposerSubmit` gives the draft to the hook exactly once and then clears the draft.
    Root package builds clean.
  timestamp: 2026-12-10T14:08:30.296470+00:00
- actor: claude-code
  id: 01m9g7270z6x2renj22s4v6f3b
  text: |-
    ### test — green (unit)
    - evidence: full unit suite, SWIFT_BACKTRACE=... /tmp/sah-build-remote swift test: 2710 tests in 330 suites passed, plus 61 in 13 suites passed (log composer-unit2.log). First run (composer-unit1.log) had 12 issues: the registry fixture of ComposerCommandRegistrationTests lacked the scope node that `.commandScope` gives in a view, and three expected-verb tables lacked sendNow; fixed in the tests.
    - commit: 9845a8be
    - next: hosted run of EditorKitPromptEditorHostedTests|PromptInputViewHostedTests, after "go".
  timestamp: 2026-12-10T14:52:35.231705+00:00
- actor: claude-code
  id: 01m9g98at08k3c7nm4n05jkw57
  text: |-
    ### test — red (hosted, composer-hosted1.log)
    28 tests in 2 suites, 3 issues:
    1. returnWithBlankTextSendsNothing: Return on a blank draft inserted a new line ("\nHello"). Cause: EditorKit's EditorView edits in place only with a commit receiver (`editsInPlace = isOneLineField || commitReceiver != nil`), and only an in-place edit has Commit Edit. Removing `.onEditorCommit` removed the receiver. Fix (uncommitted): `.onEditorCommit { _ in }` back, sending nothing, so a blank Return ends the edit as before.
    2+3. escapeInTheEditor(InAHostScope)DoesNotStopTheRunningTurn: Esc started session/cancel. Cause: the test window has no `nav.drillOut`; the composer's Esc binding is keymap-only, so its perform finds nothing, the key walk goes on to the next eligible binding, the thread's Esc → Stop. Test fix (uncommitted): register the EditorKit nav commands as a host window has (as oneEscapeWithNothingToCancelLeavesTheComposer does), and also expect the editor to lose the focus. Open point: wherever nav.drillOut is absent or declines, Esc in the composer still falls through to Stop.
    Both packages build locally. Waiting for "go" for a hosted re-run.
  timestamp: 2026-12-10T15:30:52.864036+00:00
- actor: claude-code
  id: 01m9g9hqdn55m1awh4g25hxc3s
  text: |-
    ### implement — changed (commit bcc8281d)
    Coordinator decision: new command Leave Composer (`agent.leaveComposer`, group compose, Session menu, title "Leave Composer"). Available while a text input has the focus; keeps the draft; runs nav.drillOut when the window has it, else the probe's window resigns the first responder (AgentComposerHook.leave). Esc at the composer scope binds to it (same nested-control `when`), replacing the bare nav.drillOut binding; Vim insert mode keeps Esc for Leave Insert Mode (editor rows first). `.onEditorCommit { _ in }` back with its why-comment (EditorKit edits in place only with a commit receiver).
    Tests: LeaveComposerCommandTests (runs with no key; unavailable with no text input), ComposerCommandRegistrationTests Esc → agent.leaveComposer; hosted: Esc with no nav commands leaves and does not stop (new), Esc with nav commands (thread and host scope) leaves and does not stop. Both packages build locally. The new unit tests have not run remotely yet.
    next: hosted run (SAH_REMOTE_WINDOW=1), filter EditorKitPromptEditorHostedTests|PromptInputViewHostedTests, after "go".
  timestamp: 2026-12-10T15:36:00.693496+00:00
- actor: claude-code
  id: 01m9gcm4sf3bxyswz2yeg4hf8b
  text: |-
    ### test — green
    - evidence: hosted (SAH_REMOTE_WINDOW=1, EditorKitPromptEditorHostedTests|PromptInputViewHostedTests): 29 tests in 2 suites passed (composer-hosted2.log). Full unit suite: 2713 tests in 331 suites passed, plus 61 in 13 suites (composer-unit2... log composer-unit2.log overwritten by this run's unit step). Commits 9845a8be, bcc8281d. Working tree clean (Package.resolved gitignored, not committed).
    - next: /review.
  timestamp: 2026-12-10T16:29:45.647383+00:00
- actor: claude-code
  id: 01m9gdr96yzf491zn6zeg3dwak
  text: |-
    ### implement — changed (commit 8300c3fc), review blockers
    1. Esc of the composer: Leave Composer is registered at the composer scope whenever `target.registers(.leaveComposer)`, independent of groupsOff. Test: escapeIsLeaveComposerWhileTheHostTurnsTheComposeGroupOff (compose off, a turn runs, Esc → agent.leaveComposer at the composer scope, not Stop). `theDeregistrationRemovesTheEscapeOfTheComposer` stays as is: it tests teardown, and after the deregistration Esc does go on to Stop.
    2. Leave Composer availability: `AgentComposerHook.isEditing` — the first responder is an editable text view whose visible center is inside the probe behind the editor. Tests: a field of another view has the focus → unavailable, and perform does not leave.
    3. ^e7crhz9 folded in and moved to done: Stop button → `promptStopAction` → Stop. Tests: runs Stop; with control off, no cancel.
    4. AgentKeymap comment fixed.
    Both packages build locally. Next: sequence hosted (EditorKitPromptEditorHostedTests|PromptInputViewHostedTests|ComposerSessionModelHostedTests, SAH_REMOTE_WINDOW=1) then the full unit run, after "go".
  timestamp: 2026-12-10T16:49:29.822473+00:00
- actor: claude-code
  id: 01m9gfch170378rtedn2g0ykt4
  text: |-
    ### test — green (after rebase onto main d6ccdea3, no conflicts)
    - evidence: hosted (SAH_REMOTE_WINDOW=1, EditorKitPromptEditorHostedTests|PromptInputViewHostedTests|ComposerSessionModelHostedTests): 39 tests in 3 suites passed (composer-hosted3.log). Full unit: 2718 tests in 331 suites + 61 in 13 suites passed (composer-unit3.log).
    - commits after the rebase: a2c2547e, e7bd67a7, de6ac9dc (de6ac9dc was 8300c3fc; ^e7crhz9's note names 8300c3fc).
    - next: /review.
  timestamp: 2026-12-10T17:18:01.767947+00:00
position_column: done
position_ordinal: ffffffffffad80
title: 'Composer commands: Send Message, Send Now and Stop at the composer scope; no direct send or cancel path'
---
Key review 2026-12-10 (/tmp/sah-shared/key-review.md, AgentViewKit). The user's rule: each key is only a keymap binding to a command (D255, D258).
Findings: EditorKitPromptEditor.swift:163 (`onEditorCommit`) and :426-434 (`submitAction`): `agent.send` runs only as a SIDE EFFECT of `edit.commit`. ⌘Return goes to `edit.submitNow` and is also bound to `agent.send` in AgentKeymap.swift:154 (two paths for one key). PromptInputView.swift:341-351: with no agent command scope, Return calls `submit()` and Esc calls `cancel()` directly (HARD-CODED). Esc is bound to `edit.cancel`, not to Stop.
Commands first:
- Send Message (`agent.send`): available when the draft is not empty and the session can take a prompt; sends the draft.
- Send Now (`agent.sendNow`, new): available while a turn runs; sends at once.
- Stop (`agent.cancel`): available while a turn runs; ends the turn.
- Cancel Edit (EditorKit): unchanged for a draft (D137(d): Esc leaves and keeps the draft).
Keymap: Return → Send Message as the composer's default action, with `takesReturnInFields` (EditorKit; see ^jsjt7y8). ⌘Return → Send Now. ⇧Return → Insert New Line. ⌘. → Stop. Esc → Stop only outside a text input (D137(i)).
Register these at the composer's own scope when no agent scope exists, and remove the direct closures. Tests: each command run with no key, and each key sent through the real key path. Depends on EditorKit's takesReturnInFields. #keys #commands