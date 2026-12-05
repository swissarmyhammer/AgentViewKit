---
assignees:
- claude-code
position_column: doing
position_ordinal: '8580'
title: 'Diff view: the Attach, Accept and Reject buttons show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. The title is the tooltip (`.help`) and the accessibility label.

## What

File: `Sources/AgentViewKit/Diff/DiffView.swift`, type `DiffView`.

Current look: a diff with host actions (`DiffActions`) shows the button "Attach to prompt" for the selected file, and "Accept" and "Reject" in the row of each hunk, each with an icon and a caption when the row has room. The default gallery image `diff-light.png` has no host action, so it shows no button.

- [ ] `DiffView.attachButton(file:actions:)`: the "Attach to prompt" `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `DiffView.attachIdentifier`.
- [ ] `DiffView.hunkRow(_:index:file:actions:)`: the `HStack` of the row gets `.editorButtonCaptions(.hidden)`, so "Accept" and "Reject" show only their icon (`DiffView.acceptSymbol`, `DiffView.rejectSymbol`). Keep the accessibility labels "Accept hunk N" and "Reject hunk N", and `DiffView.acceptIdentifier(for:)` and `DiffView.rejectIdentifier(for:)`. The header text of the hunk stays: it is data.
- [ ] Make sure that the tooltip of each button is its title ("Accept", "Reject", "Attach to prompt"). EditorKit gives the caption as the tooltip while the caption is hidden.
- [ ] Update the doc comments of the two functions.

Leave out the file chips of the diff (`DiffView.fileChipIdentifier(for:)`): their text is a file name.

## Acceptance Criteria

- [ ] In a wide diff with `onAttach`, `onAccept` and `onReject`, each of the three buttons shows only its icon.
- [ ] Each button keeps its identifier and its accessibility label.
- [ ] A press on each button calls the same host function with the same values as before.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Diff/DiffViewIconOnlyTests.swift`: lay out `DiffView(patch: PreviewFixtures.smallPatch)` with a `DiffActions` that has the three functions (set it the way the kit gives `DiffActions` to a `DiffView`) with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `DiffView.acceptIdentifier(for: 0)` has the same width as the frame of a reference `EditorButton` with `DiffView.acceptSymbol` and `.editorButtonCaptions(.hidden)`. This fails before the change, because the wide row shows the caption.
- [ ] The same file: the accessibility label of the Accept button is "Accept hunk 1", and of the Reject button "Reject hunk 1".
- [ ] The same file: the same width check and the label "Attach to prompt" for `DiffView.attachIdentifier`.
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window.
- [ ] Add a gallery image of a diff with the three actions to `ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift` (next to `diff`), and look at it in light and in dark. Run `swift package update` in `ScreenshotTests` first. Run `swift test --filter Diff`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.