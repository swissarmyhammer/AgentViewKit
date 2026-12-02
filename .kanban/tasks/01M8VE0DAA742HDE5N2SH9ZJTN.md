---
assignees:
- claude-code
depends_on:
- 01M8VDTXHBESG7BMESJC08ZSC3
- 01M8VE09ZA8CM578YNHQEP8YW6
position_column: todo
position_ordinal: '8280'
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