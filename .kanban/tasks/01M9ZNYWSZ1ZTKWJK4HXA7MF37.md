---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd880
title: 'Paths: the permission card shows the folder of a command as code text, and no file of a tool call'
---
## 1. The folder of a command subject

Where: `Sources/AgentViewKit/HumanInTheLoop/PermissionView.swift:339-362` (`commandSummary`), line 347. Gallery images: `permission-card`, `request-deck-bar`, the `permission` states.

Today: `Label(command.cwd.rawValue, columnSymbol: Self.directorySymbol)` (`AgentSymbol.folder`, the SF Symbol `folder`): the raw absolute path with no `~`, in the code font and the secondary colour, with no line limit, so a long folder wraps to two or more lines in a card. It has no tooltip and no press. The one accessibility element of the summary reads "Command <command>, in <path>".

Should be: the folder path chip of the kit under the command line, in the symbol column of the card. With less room it drops the parent folder, then the name, and keeps the icon; the whole path is the tooltip. The summary keeps its spoken text "Command <command>, in <whole path>", because a person who approves a command must hear where it runs.

Design question: on a permission card the folder is part of what the person approves. Recommendation: still the chip, but the card gives the chip the full width of the card on its own line, so the name and the parent show in each card width that the deck permits (`RequestDeckLayout`); the icon alone is only the last step.

## 2. The files of a tool call subject

Where: `PermissionView.swift:302-312` (`toolCallSummary`). Today the card shows the title of the call and its kind. The `locations` of the same `ToolCallEntry` do not show, so the card for "Edit Lexer.swift" shows the path only inside the agent's title text. The tool call row in the thread shows the same call with location chips (`Items/ToolCallView.swift:864-866`).

Design question: should the card show the location chips of the call? Recommendation: yes, the same `ToolCallLocationChips` row under the title, because the file is what the person approves, and the title is the agent's own words.

## Test that proves it

`IntegrationTests/Tests/IntegrationTests/HumanInTheLoop/PermissionViewHostedTests.swift` (command fixture at line 88): the card of a command subject holds one path chip with the accessibility value of the cwd, and no static text with the raw path; at the smallest card width the card height does not grow with the length of the folder. `Tests/AgentViewKitTests/HumanInTheLoop/PermissionViewMinimumHeightTests.swift`: the minimum-height contract holds with a long cwd. For part 2: the card of a tool call with two locations holds two location chips with the identifiers of `ToolCallView.locationIdentifier(for:index:)`.

#paths #design