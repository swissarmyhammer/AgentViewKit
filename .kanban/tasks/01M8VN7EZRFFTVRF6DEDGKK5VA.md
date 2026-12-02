---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vp2zvhpzac1w75kyysdv2b
  text: |-
    ### implement — changed
    - cause: EditorKit 8368c8aa (^ffcr89d) gives EditorToolbarButton a focus-ring inset. Since then the button is 26 pt in a view with no window (scale 1) and 27 pt in a window of scale 2 (measured). TranscriptRowProbe sized its chrome views with no window, so the cached height of each row with a toolbar button was 1 to 3 pt less than the mounted row. Bisect: 015242c2 passes, 8368c8aa fails.
    - fix: the probe sizes each view in TranscriptRowProbeWindow, a borderless window that is never ordered in, at the backing scale of the screen, as the mounted rows are.
    - evidence: swift test with EditorKit d061fee2: 2360 passed (was 135 issues). IntegrationTests and ScreenshotTests build.
  timestamp: 2026-12-02T15:31:06.225822+00:00
position_column: done
position_ordinal: ffffffffee80
title: 'Adopt EditorKit d061fee2: transcript row height measures are 1 to 3 pt off'
---
## What
Testudo asked AVK to pin EditorKit main d061fee2 (the dark symbol contrast fix ^bd2eq15, for card 01M8VF5WEZXAGAM25BC6DQ1JFW). With that pin, the root `swift test` has 135 issues in 14 tests. All are transcript row height checks: the cached, flat or static height of a row is 1 to 3 pt less than its mounted height.

Rows: agentFenced, agentFencedJSON, agentFencedLong, agentFencedPlain, commandOutput, commandOutputLong, agentProse and userMessage with actions, thought. Tests: TranscriptRowMeasureTests, TranscriptStaticRowTests, TranscriptRowChromeTests, TranscriptStaticCodePictureTests, TranscriptFlatRowTests, TranscriptMotionEndTests, TranscriptItemDecorationTests, ConversationDefaultExpandedBlocksTests.

The old pin was 8d646e31. Find the EditorKit commit that changes the height (bisect the 25 source commits between 8d646e31 and d061fee2). If the change is intended, update the AVK measure (the chrome rule, the static code picture or the flat row) to match it. If it is a regression, report it to editorkit-a0.

## Acceptance Criteria
- [ ] The root `swift test` passes with EditorKit d061fee2 or later.
- [ ] The cause commit is named on this card.

## Tests
- [ ] The existing row height tests above pass. No tolerance is made wider.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #editorkit #bug #test