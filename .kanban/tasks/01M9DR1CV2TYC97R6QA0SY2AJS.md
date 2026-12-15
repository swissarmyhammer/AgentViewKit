---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffa480
title: 'StatusBar: a Dismiss action beside the host action (KanbanViewKit ^k97m1gh)'
---
KanbanViewKit (2026-12-09, for TestudoApp ^s1k05fk): the board refusal banner shows a host button (e.g. "Open Models Settings" when a rule check fails) AND keeps its Dismiss button. Today `StatusBar(message:action:identifier:)` (AgentViewKitStyle) has one `Action` slot. Proposal: `StatusBar(message:action:dismiss:identifier:)` with `dismiss: Action?` (from `makeDismiss`) shown after `action`, in the same action style; the present init stays. Tests: both buttons show, in order, with their accessibility labels; the old init unchanged; snapshot of the bar with two actions. Send KanbanViewKit (kanbanviewkit-15) the main id. #feature