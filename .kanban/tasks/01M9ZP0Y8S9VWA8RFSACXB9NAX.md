---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0ja3p2z26re8w0y7g71fda
  text: 'Done on main in e7747e1c (commit 2afb99c1; crash fix of the token height in e7747e1c): the @file token is a PathChip through FileReferenceTagRenderer, the attachment chip is AgentPathChip, the completion row uses the same file symbol. The one icon per file type and the selected tint of the token wait on EditorKit (request sent to editorkit-93); the icon part is card c6v56hp.'
  timestamp: 2026-12-16T23:16:59.202784+00:00
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffdb80
title: 'Paths: the composer shows one file three ways (mention chip, attachment chip, completion row)'
---
## Where

- The `@file` reference in the prompt text: `Sources/AgentViewKit/Input/EditorKitPromptEditor.swift:63-65` and `:799-829` (`attributedText`): the range of an accepted reference gets a `link` attribute with the file URL, and the EditorKit editor draws the range as its token chip.
- The row of attached files above the editor: `Sources/AgentViewKit/Input/AttachmentChips.swift:196-213` (`AttachmentChip`; see the attachment chip card).
- The rows of the `@` completion list: `Sources/AgentViewKit/Input/FileReferenceSource.swift:160-172`: label = the name (with `/` after a folder), detail = the parent directory, symbol = `AgentSymbol.folder` or `AgentSymbol.file` (`Items/AgentSymbol.swift:204,207`, the SF Symbols `folder` and `doc`).

Gallery images: `composer-idle`, `composer-running`, `composer-completion-list`, `thread-external-composer`.

## What shows today

One file can be in the composer in three looks at one time: a token chip in the text with the relative path as typed (`@Sources/Parser/Lexer.swift`), a two-line card with the Finder icon, the name and the size, and a list row with an SF Symbol, the name and the folder. None of the three is the path chip, and each has its own icon. The token chip shows the path as text of the prompt, so a long path wraps with the text of the editor.

## What it should be

- The token of an accepted file reference has the face of the path chip: the file icon and the name, with the whole path in the tooltip and as the accessibility value. The text that goes to the agent does not change. This is the main fix: it stops a long path from wrapping in the editor.
- The attached files row: see the attachment chip card.
- The completion rows are a list, not chips. They keep name and folder in columns, but take the same file icon as the chip (see the icon card), and the folder column follows the chip's `~` rule.

## Work

The editor draws its tokens in EditorKit (`EditorKit/Sources/EditorSwiftUI/TokenChips.swift` and the editor's link runs). This repository does not change EditorKit: first find out what the editor lets a host set for the face of a linked range; if it has no way to give a file token an icon and a short label, report an EditorKit request to the coordinator.

## Test that proves it

A hosted composer test (`IntegrationTests/Tests/IntegrationTests/Input/`): after the acceptance of `@Sources/Parser/Lexer.swift`, the token element has the label `Lexer.swift`, the accessibility value of the whole path, and the width of a chip, not of the whole typed path; the submitted prompt still holds the `resource_link` of the file. The completion row of a file and the chip of the same file show the same icon.

#paths #composer #cross-repo