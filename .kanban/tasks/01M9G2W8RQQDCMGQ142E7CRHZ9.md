---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9gdr07k00q4m4wzyz5895pg
  text: 'Folded into ^vwbnk6s (commit cc7e4cab): the Stop button of DefaultPromptAccessory runs Stop (`agent.cancel`) through the composer''s stop action (`promptStopAction`, PromptInputView → target.perform(.cancel)). Unit tests in ComposerScopeCommandsTests: the action runs Stop; with `.agentCommandGroups(off: [.control])` it starts no cancel. Hosted press: ComposerSessionModelHostedTests.theStopButtonSendsSessionCancel.'
  timestamp: 2026-12-10T16:49:20.627839+00:00
- actor: claude-code
  id: 01m9gdr302rtpp0wcq9e2fv6ng
  text: 'Correction: the commit is 8300c3fc, not cc7e4cab.'
  timestamp: 2026-12-10T16:49:23.458870+00:00
- actor: claude-code
  id: 01m9gdvkf42r80e61tm1n7hdgv
  text: After the rebase onto main d6ccdea3, the fix commit 8300c3fc is now de6ac9dc (lane composer, ^vwbnk6s).
  timestamp: 2026-12-10T16:51:18.628239+00:00
- actor: claude-code
  id: 01m9gfchw426yy24aczg6v5yan
  text: After the rebase of the composer lane onto main d6ccdea3, the commit is de6ac9dc (was 8300c3fc).
  timestamp: 2026-12-10T17:18:02.628792+00:00
position_column: done
position_ordinal: ffffffffffac80
title: The Stop button of DefaultPromptAccessory runs Stop (`agent.cancel`), not session.startCancel
---
Found in ^vwbnk6s. Command: Stop (`agent.cancel`).

DefaultPromptAccessory.stopButton calls `session?.startCancel(reporting:)` directly. The user's rule: each behavior is a named command. The button must run Stop (`agent.cancel`) through the command target of the composer (the thread scope, or the composer's own `agentComposer` scope with no agent scope), as the Send button runs Send Message through `promptSubmitAction`. Its enabled state follows the availability of Stop.

Tests: a unit test that the button's action runs `agent.cancel` (no key), and one hosted press of the button that starts `session/cancel`. #commands