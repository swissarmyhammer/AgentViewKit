---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffa180
title: Bind Submit Answer to EditorKit's StandardRole.defaultAction
---
EditorKit (2026-12-09) adds `StandardRole.defaultAction` (Return in CUA, matching keys in Emacs / Vim normal mode) at a non-text scope; a text field keeps edit.commit / edit.insertNewline. When it lands: bind AgentViewKit's `agent.submitElicitation` ("Submit Answer", the elicitation form) to the role instead of its own Return key binding (from b16458c0, card 7ppdv6f); unavailable → Return goes on. Also: EditorKit makes a second mount on one scope path a loud diagnostic; AgentViewKit's elicitation form already registers `CommandDefinition.cancel(isActive:_:)` in its one mount (the intended way). #feature