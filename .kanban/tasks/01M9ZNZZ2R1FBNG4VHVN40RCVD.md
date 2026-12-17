---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0ja1e92866c1tcekxdvgrw
  text: 'Done on main in e7747e1c (commit 2afb99c1 of that push): AttachmentChip is AgentPathChip (scope, drag, context menu, press selects in the inspector); full path as tooltip and accessibility value. Left over, an EditorKit request: PathChip help detail so the tooltip can add the file size the old chip showed.'
  timestamp: 2026-12-16T23:16:56.905637+00:00
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd980
title: 'Paths: the attachment chip is a second file chip with its own shape, a cut name and no path tooltip'
---
## Where

`Sources/AgentViewKit/Attachments/AttachmentChip.swift:60-80`. Shown by:

- the composer row of attached files, `Sources/AgentViewKit/Input/AttachmentChips.swift:196-213`;
- `AttachmentView` for a type with no other renderer and for a preview that cannot load (`Attachments/AttachmentView.swift:45-46,84-86`, `AttachmentPreview`);
- a binary resource whose write failed, `Content/Blocks/BlobResourceView.swift:46-47`.

Gallery images: `attachment-chip` states, `composer-idle`, `composer-running`, `thread-external-composer`, `file-icons`, `attachment`.

## What shows today

A two-line card: the Finder icon of the file (`FileIcon`, 28 pt), the name, and the size under it, on a quaternary fill with the medium corner radius. Compared with the path chip:

| | Path chip | Attachment chip |
|---|---|---|
| Shape | capsule, one line, chip height | rounded rectangle, two lines |
| Icon | `EditorSymbol.file(kind)` | Finder icon of the file type |
| Text | name, then folder | name, then size |
| No room | drops folder, name; icon alone | name cut in the middle with `…` (`.truncationMode(.middle)`, line 66) |
| Tooltip | whole path | none |
| Accessibility value | whole path | none |
| Folder shown | yes | never |

So a file that a person attaches, and the same file as a location of a tool call, are two different chips, and the attachment one breaks the rule twice (a cut name, no path tooltip). In the composer the row scrolls sideways (`EditorScrollView(.horizontal)`, `AttachmentChips.swift:194`), so the chip never gets less room there.

## Design question

Is the attachment chip a path chip? Recommendation: yes for the composer row and for the fallback in the thread. Draw the kit's path chip (icon, name, folder; the remove button stays beside it in the composer), and show the size in the tooltip after the path and in the inspector. Reasons: one look for a file everywhere, the folder tells two files with one name apart (`README.md` twice), and the composer row gets lower. If the two-line card stays, it must still follow the rule: the whole path as tooltip and accessibility value, no cut name, and the icon alone when the name does not fit.

## Test that proves it

A hosted test of the composer row and of `AttachmentView` with a `.data` file: the chip element has the accessibility value of the whole path and the help text of the whole path; with two files of one name in two folders the two chips show two different texts; at a narrow width no text ends in or holds `…`, and the chip shows the icon alone. `IntegrationTests/Tests/IntegrationTests/Attachments/` holds the hosted attachment tests.

#paths #attachments #design