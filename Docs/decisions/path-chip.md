# The path chip

2026-12-16. The user: "when we show a path -- it's inconsistent ... let's DO use a path chip, and if the path does
not have enough room and needs to wrap, just show the file type icon part and have the path appear in a tooltip."

Every path that a person sees in the kit is the `AgentPathChip` (`Sources/AgentViewKit/Paths/AgentPathChip.swift`),
around EditorKit's `PathChip`. The rule:

- A path is never drawn as free text beside the chip or in place of it. It never wraps and is never cut with an
  ellipsis.
- With less room the chip drops the folder, then the counts, then the name, and keeps the symbol alone, in a circle.
- At each size the whole path is the tooltip and the accessibility value of the chip; the name is its label.
- A chip in a row of chips (`EditorChipRows`) may move whole to the next line. "Wrap" is about the text of one path.
- One icon for each file type (card ^c6v56hp): the icon of the type that Finder shows (`FileTypeIcon`, from
  `NSWorkspace`), for a file and for a folder, given to `PathChip` through its icon slot (`PathChip.Icon.image`).
  The icon alone, with no room for a name, is the whole chip, so it tells the type. The file of a diff wears a
  small badge of its change on the icon (added, deleted, modified, renamed, copied). The chips of EditorKit that the
  kit does not build (the Working Directory and Locations rows of an inspector, the URL path row) take the same
  icon from the `\.pathChipIcon` hook that `agentFileTypeIcons()` sets; `attachmentInspector(selection:)` sets it,
  and a host with an `InspectorView` of its own applies the modifier around it.
- `AgentPathChip` gives the origin of a rename as the `help` and the `label` of the chip and the selection of a diff
  file chip as `isSelected`; it keeps no wrapper of its own for them.

## What a press does

The same in each place: it changes the files of the inspector of the environment, as a press on an
`AttachmentView` does (click selects, Command-click adds or takes out, Shift-click extends). A place whose primary
action is another one passes `action:`; the chip keeps its scope, its drag and its context menu (where it has one, see below). The diff file
chip does so, because its press chooses the file the renderer shows.

Each chip with an absolute path is the `agentAttachment` scope of its file: a drag source, and the commands of
`AgentAttachmentVerb` (Open, Reveal in Finder, Copy, Quick Look), and, where the chip stands alone, their context
menu. A relative path, such as the path of a patch, has no file, so its chip has neither.

## Whose context menu (2026-12-17)

A right click anywhere in a row gives the menu of the row (the Mac convention). A chip inside a row, a tab or a
header that has a context menu of its own attaches no menu: the menu of the container wins on the whole surface,
the chip included. The chip keeps its scope, so its commands and its drag stay. The placement decides, not a flag
of each call: the public environment value `\.pathChipContextMenu` (`PathChipContextMenu`, `.own` by default,
`.container`), set with `.pathChipContextMenu(_:)` by the container. The kit sets `.container` on the row of the
session list, on each row of an `AgentRowList`, on the directory chip of the status line and on the top bar of a
thread and the `ThreadStatusHeader`. A chip that stands alone (an inspector value, the transcript, a composer
token, a diff header, a tool call location, an attachment) shows the file menu. The host sets `.container` on
its own tab, or on any row of its own, that has a context menu around a chip. Tests:
`PathChipContextMenuPointerHostedTests`.

## The test of the rule

`PathPlace.all` (`IntegrationTests/.../Helpers/PathPlaces.swift`, symlinked into `ScreenshotTests`) lists each
place that shows a path. `PathPlacesHostedTests` walks it at a narrow and a wide width, and the "Paths" section of
the review gallery shows each row. A new place that shows a path joins the list.

## The composer, the attachment and the headers of a file (lane 5)

- A file the person attaches is the same chip: `AttachmentChip` is `AgentPathChip` (scope, drag, press that selects).
  Inside an `AttachmentView` the face is a bare `PathChip` (`AttachmentFace`), because the view is the scope.
- An accepted `@file` token is drawn by `FileReferenceTagRenderer` as a `PathChip` with no press, scope or drag
  (it stands among text). The prompt text and the `link` of the range do not change.
- A completion row takes its symbol from `EditorSymbol.file(kind)`, the symbol of the chip.
- The block header of the attachment inspector and the header of a code block that has a file URL show the chip.
  A code block with no file keeps its text title.
- The size of a file is no longer on the chip. EditorKit's `PathChip` sets its tooltip to the path alone.

## The status line directory and the narrow widths of the places

- The directory module of the status line is the one `AgentPathChip`: name and
  folder with room, the icon alone with none, the whole path as the tooltip and
  the accessibility value. The Open, Reveal and Copy Path menu stays. The
  path-bar text, its forms and its home-folder shortening are gone from the
  line (`StatusLineDirectory` stays for the Finder path of the app).
- A card, a row or a header is measured at the smallest chat column the app
  gives it (200 pt, `ColumnLimits.smallAreaMinimum`), an inspector row at the
  smallest inspector column (220 pt). 72 pt is for a bare chip only.
- The folder chip of a session row takes up to four fifths of the row and the
  title keeps the rest.
