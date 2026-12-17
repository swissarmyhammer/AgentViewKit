---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffd180
title: 'Paths: one path chip for the kit, with the rule "no room: the icon alone, the path in the tooltip"'
---
The user, 2026-12-16: "when we show a path -- it's inconsistent -- like inspector-terminal-narrow-one does not use the path chip. let's DO use a path chip, and if the path does not have enough room and needs to wrap, just show the file type icon part and have the path appear in a tooltip. we need paths to display much more consistently".

This card sets the shared behaviour. Each other `paths` card depends on it.

## THE path chip

EditorKit `PathChip` (`EditorKit/Sources/EditorSwiftUI/PathChip.swift:64`). Its header says it is "the one chip of a file or a folder path of EditorKit and of each view kit". It already does most of the rule:

- `PathChipFace` (`PathChip.swift:342-351`) takes the first layout that fits: symbol + name + folder + counts, then no folder, then the name, then the symbol alone in a circle. No text is cut.
- `.help(path)` gives the whole path as the tooltip (`PathChip.swift:268`); the accessibility label is the name, the accessibility value is the whole path (`:269-270`).

The other chip views of the kit are NOT the path chip and stay what they are until their own cards: `AttachmentChip` (a two-line file card, `Sources/AgentViewKit/Attachments/AttachmentChip.swift:22`), `ElicitationTabChip`, `InlineCitationPill`, the suggestion chips.

## What is missing today

1. The kit has no one entry point. Three places build a `PathChip` three ways:
   - `Sources/AgentViewKit/Items/ToolCallLocationChips.swift:71-79`: no action on the chip; a wrapper adds inspector selection, drag and the attachment scope.
   - `Sources/AgentViewKit/Diff/DiffView.swift:247-256`: an action that selects the file of the diff; no drag, no scope.
   - `Sources/AgentViewKit/Inspection/InspectionPath.swift:93-99` through EditorInspector: an action that opens the path.
   Each other place that shows a path draws text (see the dependent cards).
2. The folder or file kind is set by hand in each place (`InspectionPath.folder`/`file`, `EditorSymbol.FileKind(diffOperation:)`, default `.document` for a location).
3. No test of the kit pins the rule at a place: "at a width that does not hold the name, the place shows the symbol alone, and the whole path is the tooltip and the accessibility value".

## What to build

- One kit view for "a path a person sees", around EditorKit `PathChip`, that each place uses: it takes a file URL or an absolute path, whether it is a folder, an optional line, and what a press does. It gives the chip the file's scope, drag source and context menu the same way in each place (today only the location chip has them).
- The rule, stated once in its doc comment and in `Docs/`: a path is never drawn as free text beside or in place of the chip; it never wraps and is never cut with an ellipsis; with less room the chip drops the folder, then the name, and keeps the icon; the whole path is the tooltip and the accessibility value at each size.
- A chip in a row of chips (`EditorChipRows`) may still move whole to the next line. "Wrap" in the rule is the text of one path, not the flow of several chips.

## Design questions, with a recommendation

- What does a press do? Today: select in the inspector (location chip), select the file of the diff (diff chip), open in the default app (inspector rows). Recommendation: keep these three, because each is the primary action of its place, and write the table in the doc of the kit view; the context menu of the file scope gives Open, Reveal in Finder, Copy Path and Quick Look in each place.
- Which icon? See the card "Paths: one file type icon".

## Test that proves it

A hosted test of the kit view at four widths (whole, no folder, name, icon alone): at each width the element has the accessibility value of the whole path and the help text of the whole path, no text of the path is cut, and at the smallest width the frame is a square. A unit test that the folder kind follows a directory URL.

#paths #design