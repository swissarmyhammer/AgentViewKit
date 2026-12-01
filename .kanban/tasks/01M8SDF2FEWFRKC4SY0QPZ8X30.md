---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sdfdh6badv3hft1ye7868f
  text: 'Correction: the What names the cards wrongly. The status bar card is ^trcbb4x (01M8SDEH1WX90TMNKVYTRCBB4X), and the `$gauge` card is ^weywm7x (01M8SDEPXEZXXNWS4YWWEYWM7X). The depends_on links are correct.'
  timestamp: 2026-12-01T18:22:07.398605+00:00
depends_on:
- 01M8SDEH1WX90TMNKVYTRCBB4X
- 01M8SDEPXEZXXNWS4YWWEYWM7X
position_column: todo
position_ordinal: '8280'
title: Status bar presets with the context gauge, on by default
---
## What
User order (Testudo ^1c29x01, D228), and the addition: "the content use should be 'on by default'".

After ^tryrcbb4x (the status bar) and ^wweywm7x (the `$gauge` reference):
1. The status-bar presets: `default` = the `$context` module with the context format `$gauge $percentage%`; `minimal` = `$context` with `$gauge` only. The `statusline` presets do not change.
2. On by default: with no `statusbar` key in any config, the `default` bar preset applies, so the gauge shows in the composer row of each session. The default value of the bar environment is this preset; the host needs no opt-in.
3. Before the first `usage` update, the gauge shows empty (0%), not nothing, so it is always visible (^wweywm7x gives the empty gauge).

## Acceptance Criteria
- [ ] The `default` and `minimal` bar presets have the formats above; the `statusline` presets are the same as before.
- [ ] With no `statusbar` setting, the composer row shows the context gauge.
- [ ] Before a `usage` update, the gauge shows at 0%.

## Tests
- [ ] Unit tests for the presets and for the default (no key) in `Tests/AgentViewKitTests/StatusLine/`. RED first.
- [ ] A hosted test that a session with no usage shows the gauge in the accessory row (window run needs a GO from testudoapp-4f).
- [ ] `swift test`: green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar