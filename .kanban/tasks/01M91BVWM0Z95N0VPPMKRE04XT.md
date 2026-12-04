---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffffc80
title: An empty file shows the icon of its type, not a blank Quick Look page
---
Request of testudoapp-d2 (2026-12-04). For a file of size 0, Quick Look gives a blank white page as its thumbnail. So `FileIcon` shows a blank page for an empty `Package.swift` or `README.md`, in the file pill (`AttachmentChip`) and in the Files rows of Testudo. Testudo has a local workaround (`Sources/TestudoKit/Windows/FileItemIcon.swift`, f079141) and removes it when this fix is on main.

## What

`Sources/AgentViewKit/Attachments/FileIcon.swift`:
- [ ] `FileThumbnails.thumbnail(of:size:scale:generate:)` asks for no thumbnail when the file has size 0 (the `.size` attribute of `FileManager.attributesOfItem(atPath:)`), and gives `nil`. It caches nothing for it, so a file that gets content later gets its thumbnail (the cache key has the modification date).
- [ ] `FileThumbnails.placeholderSource(url:type:)` gives `.type(type)` for a file of size 0, so the placeholder is the icon of the file type, as `FileIcon(type:side:)` shows.
- [ ] Update the doc comments of `FileIcon` and `FileThumbnails` (ASD-STE100).
- [ ] Gallery: add an empty `Package.swift` and an empty `README.md` to `ScreenshotTests/Tests/ScreenshotTests/FileIconGalleryFixtures.swift` (the `file-icons` image of `HostedSnapshotTests`).

## Acceptance Criteria

- [ ] For an empty `.swift` file and an empty `.md` file, `FileThumbnails.thumbnail` does not call its `generate` closure and gives `nil`.
- [ ] For the same files, `placeholderSource(url:type:)` is `.type(.swiftSource)` and `.type(UTType("net.daringfireball.markdown")!)`.
- [ ] A file with content keeps the current behavior: the existing tests of `FileThumbnailsTests` pass with no change.

## Tests

- [ ] Add tests to `Tests/AgentViewKitTests/Attachments/FileThumbnailsTests.swift` (with the counting generator of the file and `TemporaryFolder`) for the first two criteria. They fail before the change.
- [ ] Run `swift test --filter "FileThumbnails|FileIcon"` at the root, then the root `swift test`: all pass.
- [ ] Run the `file-icons` gallery test in `ScreenshotTests/` and look at the image in light and dark. HOLD: it is a window run; run it only from 16:00 local (user order of 2026-12-04).

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.