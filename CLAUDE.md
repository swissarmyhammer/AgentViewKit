# AgentViewKit

## Screenshot tests

The nested package `ScreenshotTests/` holds the screenshot tests. They make the review gallery of the kit. The gallery is the only check on colour and look.

Make the gallery again:

```
swift test --package-path ScreenshotTests
```

Open the gallery:

```
open ~/Library/Caches/AgentViewKit/screenshot-check/index.html
```

- Each run writes the full folder again: `index.html`, the key screens in `screens/`, and the other images in `snapshots/<Suite>/`.
- Each screen shows in a real window, in Light and in Dark. ScreenCaptureKit captures the window. Thus the test runner needs Screen Recording access, and the Mac must have a logged-in session that is not locked.
- CI never runs these tests. Run them locally.
- The tests read no pixel and compare no image. A test fails only when a screen cannot show or the page does not show an image. A green run does not tell you that the screens look correct. A person must look at the page.
- When you add or change a key screen, give it a title and a dated note that tells what to look at.
- Galleries of different kits can start at the same time. They wait for the UI test gate of the Mac and run one at a time.
- The rules of the gallery are in `../EditorKit/style.md`, "Review gallery".
