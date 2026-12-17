---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0jaban6fzwgh71skzx9ajs
  text: 'The one table-driven hosted test (PathPlacesHostedTests over PathPlace.all, narrow and wide) is on main in e7747e1c and green in the full IntegrationTests run. Missing: the Paths gallery section (paths-wide / paths-narrow) has never been drawn and looked at; the in-process capture is on main, so it needs one gallery run and a look.'
  timestamp: 2026-12-16T23:17:07.029765+00:00
- actor: claude-code
  id: 01ma0vd6zejezxwgz9cqz0t7tq
  text: 'Paths gallery drawn on m3u1 and read. Commits 4c60c99d and e8073575 on lane9-paths-gallery. Pictures: /private/tmp/claude-501/s/684887725735/scratchpad/paths-gallery/paths-{wide,narrow}-{light,dark}.png'
  timestamp: 2026-12-17T01:55:58.062567+00:00
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffde80
title: 'Paths: a gallery section and one test that show each place a path is shown, at narrow and wide'
---
The inconsistency lasted because no image and no test puts the path displays of the kit side by side. The gallery has `path-chip`, `diff-chip`, `attachment-chip` and `chip-rows-narrow` (`ScreenshotTests/Tests/ScreenshotTests/StateGalleryFixtures.swift:178-183`, `ChipRowsGalleryFixtures.swift`), and each shows one view alone at one width.

## What to build

1. A "Paths" section of the review gallery (`ScreenshotTests/Tests/ScreenshotTests/ReviewGallerySection.swift`): one image with one folder and one file, the same two in each row, shown by each place of the kit: tool call location chip, diff file chip, inspector Working Directory row, inspector Locations row, terminal header, permission card of a command, session Trash row, session list row, attachment in the composer, attachment fallback in the thread, attachment inspector header, code block of a file, a file source, the status line directory. Record it at the wide width and at a narrow width where the name does not fit, in Light and in Dark. A person then sees at once which place is not the chip.
2. The fixture paths: one short folder, one long folder under the home folder (so `~` shows), one file with a long name, and one path with a space.
3. One hosted test that walks the same list of places (a table of place name and view): for each place, at the narrow width, the path element has the accessibility value of the whole path and the help text of the whole path, no visible text holds the raw path or an ellipsis, and the height of the place is the same as with a short path. A new place that shows a path joins the table, so the rule holds for new views.

## Where the places are

The list of places and their file:line is in the other `paths` cards. Until a place is fixed, its row of the table is marked as a known failure with the short id of its card (`withKnownIssue`), so this card can land first and each fix removes one mark.

## Test that proves it

The table test itself, and `ReviewGallerySectionTests` (`ScreenshotTests/Tests/ScreenshotTests/ReviewGallerySectionTests.swift`) for the names of the new images.

#paths #tests