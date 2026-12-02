---
assignees:
- claude-code
position_column: todo
position_ordinal: '8380'
title: StatusBar severity icon has low contrast in dark mode
---
## What
KanbanViewKit report: in dark mode, the severity icon of the AgentViewKitStyle `StatusBar` has low contrast. The info icon is a dark blue circle with a dim glyph on the dark bar fill. The warning triangle is dark brown. The title and the text read well. The light images are correct.

Seen in the KanbanViewKit gallery: `~/Library/Caches/KanbanViewKit/screenshot-check/snapshots/Board/warning-banner-dark.png`, `refusal-banner-dark.png` and `stream-banner-dark.png`.

Find the icon color of `StatusBar` in `Sources/AgentViewKitStyle/` and use a severity color that has contrast on the dark bar fill.

## Acceptance Criteria
- [ ] In dark mode, the info and warning icons of `StatusBar` have a contrast ratio of 3:1 or more against the bar fill (WCAG 2.2, 1.4.11).
- [ ] The light look does not change.

## Tests
- [ ] A unit test that resolves the icon color and the bar fill in the dark appearance and checks the contrast ratio.
- [ ] `swift test` is green, and the gallery banners look correct in dark mode (window slot from testudoapp-4f).

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #a11y #cross-repo