---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0jac46tq6qa2cs0rmb7wgv
  text: 'Missing: EditorKit. PathChip draws one generic document symbol; the kit''s Finder-style FileIcon per type needs the icon slot / environment icon hook of PathChip (request with exact API sent to editorkit-93). After that the kit sets the one icon source and removes its other three.'
  timestamp: 2026-12-16T23:17:07.846480+00:00
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffe080
title: 'Paths: one file type icon; today a file has four different icons (decide)'
---
The user's rule says a chip with no room shows "just the file type icon part". Then the icon is all that a narrow chip tells, so it must be the icon of the type of the file, and the same icon in each place.

## What shows today: four icon sources for a file

1. The path chip: `EditorSymbolImage(.file(kind))` (`EditorKit/Sources/EditorSwiftUI/PathChip.swift:390`). One generic document symbol for each file, one folder symbol, and the change symbol for a file of a diff (`EditorSymbol.FileKind(diffOperation:)`, `Sources/AgentViewKit/Diff/DiffView.swift:249`). A `.swift` file, a `.png` and a `.zip` have the same icon. An icon-only chip of a location tells nothing about the file.
2. `FileIcon` (`Sources/AgentViewKit/Attachments/FileIcon.swift:17`, D196): the icon of the file type from `NSWorkspace`, as Finder shows it. Used by `AttachmentChip` (`AttachmentChip.swift:62`) and the header of `ArtifactView` (`ArtifactView.swift:66-72`).
3. The language icons of the kit (`Sources/AgentViewKit/Resources/LanguageIcons`, `Code/CodeBlockView.swift:266-272`): the header of a code block, also when the block shows a file.
4. Plain SF Symbols `folder` and `doc` (`AgentSymbol.folder`, `AgentSymbol.file`, `Items/AgentSymbol.swift:204,207`): the folder of a command on the permission card (`HumanInTheLoop/PermissionView.swift:127,347`) and the `@` completion rows (`Input/FileReferenceSource.swift:171`).

Gallery image that shows sources 2 and the row icons together: `file-icons`, `row-source-icons`.

## Design question

Which icon is "the file type icon" of the path chip? Recommendation: the Finder icon of the type (source 2, `FileIcon` below its preview size, which is the `NSWorkspace` type icon and needs no read of the file content), for a file and for a folder, in each path chip. Reasons: it is the icon the person knows from Finder, it differs by type so an icon-only chip still tells what the file is, and D196 already chose it for attachments. The diff chip keeps its change in the counts, in its label, and in a small change badge on the icon, so an icon-only diff chip still tells added, changed or deleted. The code block header keeps the language icon only for a block with no file.

## Work

`PathChip` draws its own symbol and has no slot for another icon. This repository does not change EditorKit: report an EditorKit request to the coordinator (an icon slot on `PathChip`, or a file-type icon source that `EditorSymbol.FileKind` can take). The kit's path chip view (shared card) then gives `FileIcon` to the chip, at the chip's symbol size.

## Test that proves it

`Tests/AgentViewKitTests/Attachments/FileIconPlacesTests.swift` lists the places of `FileIcon`: add the path chip, the completion row and the permission card folder. A hosted test: the chip of a `.swift` file and the chip of a `.png` file draw two different icons, and a chip squeezed to its icon draws the same icon as the full chip. Extend the `file-icons` gallery image with the path chip at full and at icon-only width for six types and a folder.

#paths #design #cross-repo