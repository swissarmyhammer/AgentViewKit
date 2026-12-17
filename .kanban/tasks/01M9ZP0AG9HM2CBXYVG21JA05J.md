---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0ja25qtdzscekd3gzmzw5f
  text: 'Done on main in e7747e1c (commit 2afb99c1): the attachment inspector block header and the code block of a file show AgentPathChip; hosted tests read the chip by its label. Not changed: the flat static-row header (TranscriptFlatRow) still draws the text title.'
  timestamp: 2026-12-16T23:16:57.655284+00:00
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffda80
title: 'Paths: the headers of a file (attachment inspector block, code block of a file) show a bare name as text'
---
Two headers name a file on disk with its last path part only, as title text.

## 1. The block header of the attachment inspector

Where: `Sources/AgentViewKit/Attachments/AttachmentInspector.swift:409-421` (`block(of:)`): `BlockHeader { Text(file.attachment.name) } actions: { AttachmentActions(...) }`. The inspection has one field, the preview (`:287-298`).

Today: the name of the file as plain title text, then the action buttons. The inspector of a file shows its folder nowhere: no path row, no tooltip on the name. The inspectors of a session, a terminal, a tool call and a user message all show their paths as path chips. Gallery images: `attachment-inspector`, `inspector-attachment-host-*`, `inspector-attachment-builtin-one`, `-two`, `-narrow-one`.

Should be: the title of the block is the path chip of the file: icon, name, folder. In the narrow column (`inspector-attachment-builtin-narrow-one`, `InspectorGallery.swift:46`), where the title and the buttons do not fit on one line, the chip drops the folder, then the name, before the header goes to its narrow form; the whole path is the tooltip. `AttachmentInspector.nameIdentifier(of:)` stays the identifier of the title.

## 2. The header of a code block that shows a file

Where: `Sources/AgentViewKit/Code/CodeBlockView.swift:151-158` (`CodeBlockHeader(title:iconName:)`, title from `title(language:filename:)`, `:213-215`). The file callers: `Attachments/AttachmentPreview.swift:246` (`filename: attachment.name`) and `Content/Blocks/ResourceBlockView.swift:48-53,76-78` (the last part of the URI of an embedded resource).

Today: the language icon of the kit (`Resources/LanguageIcons`) and the bare file name as title text. No folder, no tooltip with the path, no press. Gallery images: `code-block`, `attachment`, `thread` (a source file attachment).

Should be: when the block shows a file (it has a file URL), the title is the path chip of the file, with the same narrow rule. A code block with no file (a Markdown fence with a language, the Input and Output JSON of a tool call, `ToolCallView.swift:929`) keeps its text title: that title is not a path.

Doubtful, listed here and not changed: a file name that the agent writes in the info string of a Markdown fence is the agent's text.

## Test that proves it

- `IntegrationTests/Tests/IntegrationTests/Attachments/` hosted inspector tests: the title element of a block has the accessibility value of the whole path of its file; at the narrow built-in width the header is one line or its narrow form, and no text of the name is cut.
- A hosted test of `AttachmentView` of a `.swift` file: the header of the code block holds a path chip with the path of the file; a `CodeBlockView(code:language:)` with no file holds none.
- Record the inspector attachment images and `code-block` again.

#paths #attachments #inspector