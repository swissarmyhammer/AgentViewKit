---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9880
title: Delete the copied secret word rule; use EditorSecrecy.namesSecret
---
EditorKit agreed (2026-12-08) to move the secret word rule into EditorCore as `EditorSecrecy.namesSecret(_:)` (its secret2 lane, after ^5ge59wm). When the commit comes: pin it, replace Sources/AgentViewKit/Elicitation/ElicitationSecretKey.swift's copied rule with `EditorSecrecy.namesSecret`, delete the copy and its equality test, keep the elicitation secrecy tests green. #cleanup