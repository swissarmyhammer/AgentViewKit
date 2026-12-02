---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vrhhnehv0bcwk0g2x7wy72
  text: |-
    ### review — clean
    - evidence: the gallery page has the key screens "Status Bar – Context" (the real composer row with the gauge at 0, 45 and 85%) and "Status Bar – Context Popover" (the popover content at 45%), light and dark, each with a dated note (commits 8a756975, 1a842c85, 622eac47). Page test passed again in the GO slot on 2026-12-02 on EditorKit 569ca6b8.
  timestamp: 2026-12-02T16:14:00.366896+00:00
depends_on:
- 01M8VDTXHBESG7BMESJC08ZSC3
- 01M8VE09ZA8CM578YNHQEP8YW6
position_column: done
position_ordinal: fffffffff180
title: 'Gallery screen Status Bar – Context: gauge at 0, 45, 85% and the popover open'
---
## What
Final design from the user (Testudo D228). Part 3 of 3. Do it after the other two parts.

- A new gallery screen "Status Bar – Context" in `ScreenshotTests/Tests/ScreenshotTests/` (see `StatusLineGalleryFixtures.swift` and `HostedSnapshotTests.swift`). It shows the status bar gauge item at 0%, 45% and 85% (the three tints), light and dark.
- A second screen shows the gauge popover open on a session at 45% with a breakdown, light and dark.

## Acceptance Criteria
- [ ] The gallery has the two screens, light and dark, and they show the three tints and the open popover.

## Tests
- [ ] `swift test` in ScreenshotTests writes the new PNGs. This run needs a GO window slot from testudoapp-4f.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar #testudo-request #test