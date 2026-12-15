---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9as8vwxged627ycwt1r84qg
  text: 'Tool plan accepted (2026-12-08; TestudoApp catalog-contract.md 1e06c3fd, Extras SHARED-SURFACES.md 035050d, part 9 = the order). For the view kits: "the documents that move at step 5, as tasks; nothing to start". Check of AgentViewKit: no GraphQL document and no `_sah/` call in Sources, Tests, IntegrationTests or the docs. So 0 new tasks. This card stays as the one watch: at step 5 (the host and the app move to the one endpoint), check again that no kit document or call moved, and update the docs of the session list Trash (lane F) if the host''s session management moves to the `sessions` group. FolderWatch: no task (the plan says so).'
  timestamp: 2026-12-08T12:15:20.989132+00:00
- actor: claude-code
  id: 01m9vtfn52w986cw1bqp67ppwm
  text: 'Closed (2026-12-14): this is a design and watch note, not work. Its own text says "no tool change"; the check it asks for (no kit GraphQL document or `_sah/` call moved at step 5) holds on main: AgentViewKit still offers no model tool. If the host moves session management to GraphQL, only the host and the Trash docs change, and that will arrive as its own card.'
  timestamp: 2026-12-15T03:03:37.378768+00:00
position_column: done
position_ordinal: ffffffffffc980
title: The tool surface of 2026-12-08
---
User decision of 2026-12-08 (TestudoApp features/catalog-contract.md on main 1e06c3fd, "How a tool is offered to a model"): each operation declares its exposure (GraphQL, tool or both); one tool for each noun with the verb as `op`; `searchTools`, `runCode` and `graphql` (one unified endpoint of Multitool); all management of a noun (add, update, enable, disable, tag, untag, trash, restore, emptyTrash, list, show, ...) is GraphQL only.

AgentViewKit operations given to a model: NONE (0). No target imports FoundationModels or declares a model tool; nothing was added since 2026-12-01; no operation runs a GraphQL document. FolderWatch (also this session): none (0).

Work for AgentViewKit: no tool change. Watch for these, and do them when the coordinator releases the steps: (1) the session list Trash (lane F) calls `_sah/session/trash`, `_sah/session/putBack` and `_sah/session/emptyTrash` of ACPAgent today; if the host moves the management of sessions to GraphQL, the kit's Trash closures stay the same (the host gives them), so only the host and the docs change; (2) if a view of the kit must read a catalog through the unified GraphQL endpoint, that is a host closure, not a kit dependency (AgentViewKit links no Multitool). Hold on new tool operations: noted; nothing to stop. #design