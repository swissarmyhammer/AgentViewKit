---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8c80
title: 'Trash menu titles with no noun: use EditorKit paletteTitle for the noun form'
---
User decision (2026-12-07): menu titles have no noun (the Finder form). EditorKit c20791d0 (^t4zt0b6, origin/main 2026-12-08) adds `CommandDefinition(paletteTitle:)`: menus, context menus and the keybindings editor show `title`; the palette shows and matches `paletteTitle`. Change Sources/AgentViewKitStyle/Trash/TrashCommandVerb.swift `definition(...)`: `title: .static(buttonTitle)` (no noun) and `paletteTitle:` = `title(noun:)` when a noun is given (for example "Move Session to Trash"). Correct the doc of `title(noun:)` (it says the noun shows in both and that a menu title with no noun needs EditorKit). Tests: the menu title is the Finder title with no noun; the palette title has the noun; with no noun both are "Move to Trash". Needs the EditorKit pin at c20791d0 or later: do it with lane B's pin move (^s888941). Tell kanbanviewkit-15 (it registers Move to Trash with a noun) when it lands. #feature