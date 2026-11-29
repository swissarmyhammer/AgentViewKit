---
assignees:
- claude-code
position_column: todo
position_ordinal: '80'
title: No minimap tick and no copy section for an agent message with no text
---
## What

^q7kf9yw makes an agent message with no text for the user draw no row (`TranscriptEntry.drawsNoRow`). Two other views still show such a message:

- `ThreadMinimapView` draws one tick for each transcript entry, so a usage-only message has a tick with no row.
- `ThreadExporter` (Copy Thread) can write an empty Assistant section for a message of white space.

## Acceptance Criteria

- [ ] The minimap shows no tick for an entry that draws no row, and the scrub still goes to the correct row.
- [ ] Copy Thread writes no section for an agent message with no text.

## Tests

- Unit tests of the tick list and of the exported text, headless.

## Workflow

- TDD. Headless `swift test` only.