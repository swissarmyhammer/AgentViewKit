---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8y120b7t32msnzwgz0db6tk
  text: |-
    ### implement — changed
    - The headless test renders 46 chrome line cases in light and dark. No case shows the placeholder in the test environment, so the trigger depends on the window environment of the app.
    - Fix: `TranscriptChromePictures.picture(of:size:environment:)` drops a picture that has the placeholder (`RendererPlaceholder.isIn`). The key of the line goes into `undrawable`, so the renderer does not try it again. `TranscriptChromeLineView` then shows the real view of the line with no hit test.
    - Tests: TranscriptChromePictureTests (50 cases), TranscriptFlatRowTests pass.
  timestamp: 2026-12-03T13:21:17.159100+00:00
position_column: done
position_ordinal: fffffffff280
title: Chrome line pictures show the ImageRenderer placeholder (yellow box, red sign) while scrolling
---
## What
User bug (via Testudo, AVK 21230a75): while scrolling, some transcript items show a yellow background with a red prohibited sign. That is the placeholder that SwiftUI `ImageRenderer` draws for a view it cannot render (a platform view).

`Sources/AgentViewKit/Thread/TranscriptFlatRow.swift`, `TranscriptChromePictures.render(_:size:environment:)`, makes ImageRenderer pictures of `TranscriptChromeLine.view` (MessageHeader, StatusCaption, MessageActionsLookView, CodeBlockHeader, ReasoningHeader, ToolCallHeaderControl). A line whose view holds an AppKit-backed control (for example a progress spinner) gives the placeholder.

Fix: draw each chrome line with a view that ImageRenderer can render, or give no picture for a line that has a platform view. Keep the scroll speed.

## Acceptance Criteria
- [ ] No picture of any chrome line case (light and dark) has the placeholder.
- [ ] The flat row still draws each picture one time (the existing counter tests pass).

## Tests
- [ ] New test in `Tests/AgentViewKitTests/Thread/TranscriptChromePictureTests.swift`: render each `TranscriptChromeLine` case through `TranscriptChromePictures.image(of:size:environment:)` in light and dark, and fail when the image has placeholder pixels (yellow fill and red sign).
- [ ] `swift test` in the repo root: all pass, 0 failures.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug