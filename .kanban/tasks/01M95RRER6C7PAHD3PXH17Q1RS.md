---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8380
title: The review gallery groups the images by what they show, in a set order
---
## What

The user (2026-12-06): "the screenshot gallery is in effect in random order rather than thoughfully grouped for easy view".

Cause: EditorKit `ReviewGalleryLayout.suiteSections(of:notes:)` makes one page section for each `suite` string of the images, sorted by suite name, and sorts the images of a section by name. AgentViewKit gives the suite name of the test file: 60 images are in `"HostedSnapshotTests"`, 14 in `"GlassSnapshotTests"`, and the inspectors in `"Inspector"`. So the page has a section of thread images, composers, buttons, diffs and states, mixed by the alphabet. Do not change EditorKit: change the suite strings that AgentViewKit gives.

- [ ] New file `ScreenshotTests/Tests/ScreenshotTests/ReviewGallerySection.swift`: `enum ReviewGallerySection: CaseIterable` with the sections in page order, for example: Thread, Messages and tool calls, Code and output, Composer, Cards and requests, Status line and bars, Lists and rows, Buttons and controls, States, Inspectors. Its `suite` is the title with an order number in front ("01 Thread", "02 Code and output"), because EditorKit sorts the sections by suite name. Add `static func section(of name: String) -> ReviewGallerySection?`, which maps each image name to its section (by prefix: `thread`, `composer`, `states-`, `inspector-`, `row-`, `buttons-`, `status-`, and by name: `code-block`, `response-code-block`, `terminal`, `command-output`, `diff`, `diff-unreadable`, `permission-card`, `request-deck-bar`, `elicitation-form`, `sign-in-card-signing-in`, `session-notice`, ...). It gives `nil` for a name that it does not know.
- [ ] Replace the suite strings with `ReviewGallerySection.section(of: name)` in `HostedSnapshotTests.generate` and line 176 of `ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`, in `ScreenshotTests/Tests/ScreenshotTests/GlassSnapshotTests.swift` (lines 47, 161, 271), in `FloatingNoteGalleryFixtures.swift` (line 90), in `StateGalleryFixtures.swift` (`suite`, line 142) and in `InspectorGallery.swift` (`suite`, line 30). A name with no section throws, so a new image cannot go into the gallery with no group.
- [ ] Keep the key section of `ReviewGalleryScreen` at the top, as now.

## Acceptance Criteria

- [ ] `ReviewGallerySection.allCases.map(\.suite)` is in the order of the cases when it is sorted as a string, so the page shows the sections in the set order.
- [ ] Each image name that the gallery records now (for example `thread`, `thread-status-symbols`, `composer-idle`, `code-block`, `terminal`, `diff`, `states-tool-call`, `inspector-connection-...`, `buttons-narrow`, `status-line`, `row-sections`) gets a section, and the code, terminal, command output and diff images are in one section.
- [ ] `ReviewGallerySection.section(of: "no-such-image")` is `nil`, and the gallery record of a name with no section fails with an error that names the image.
- [ ] After a gallery run, `~/Library/Caches/AgentViewKit/screenshot-check/generated/` has one folder per section that has images, and no `HostedSnapshotTests` or `GlassSnapshotTests` folder.

## Tests

- [ ] New file `ScreenshotTests/Tests/ScreenshotTests/ReviewGallerySectionTests.swift` (no window): the sort order test, a parameterized test of `section(of:)` for each image name that the gallery records now (the list of names is the test data), and the `nil` test.
- [ ] `swift test --package-path ScreenshotTests --filter ReviewGallerySectionTests` passes.
- [ ] The full gallery `swift test --package-path ScreenshotTests` passes (`thePageShowsEachKeyScreenAndEachRecordedSnapshot` checks that each image is on the page). Run it through the window-run queue: send START to the Testudo queue owner, and DONE after.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.