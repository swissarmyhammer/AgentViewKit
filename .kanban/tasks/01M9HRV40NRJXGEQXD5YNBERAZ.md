---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9hx015h4fny6eyayev79v4a
  text: 'EditorKit ^0e57wwq is on EditorKit main (76f8002a, a810d03a; head c2a1d588). Standard Button regex: `(?<![A-Za-z0-9_.])(SwiftUI\.)?Butto[n](\(| ?\{(?!\s*\}))`. New `KeyEntryPointAudit.Kind.tooltip`. Do this in ^r35tfdm''s next iteration (its branch wip/r35tfdm-press-audit already uses the public scanner), after EditorKit fixes the ⌘V claim (f6300146).'
  timestamp: 2026-12-11T06:35:06.801890+00:00
- actor: claude-code
  id: 01m9w2hhd3ap7tvxcgtc08xqh9
  text: 'Done in commit 24290d57: AgentViewKit''s own Button pattern is gone (the standard pattern skips MessageActionsLook.Button, checked by commandButtonsAndOtherNamesAreNoEntryPoints), and each tooltip entry has kind .tooltip with the reason that the tooltips stay (decision of 2026-12-11). KeyEntryPointAuditTests 6 passed; full unit run 2911 passed on EditorKit 7db0aff3.'
  timestamp: 2026-12-15T05:24:27.683221+00:00
position_column: done
position_ordinal: ffffffffffcc80
title: 'Key audit: use EditorKit''s standard Button pattern and the .tooltip kind when they land'
---
EditorKit took two notes from ^r35tfdm (editorkit-29, 2026-12-10), queued after ^67yvwr4 and the ToggleField description:
- the standard raw-Button pattern will skip `<Identifier>.Button(` (except `SwiftUI.Button(`);
- `Kind` gets `.tooltip` (list a tooltip only while its removal is pending, with the card in the reason).
When that EditorKit commit is on main and pinned (same pin step as ^t68hsxt, ^t1ftgpv, ^wpvq9v2):
- [ ] Tests/AgentViewKitTests/Commands/KeyEntryPointAuditTests.swift: drop AgentViewKit's own Button pattern and use the standard one; check that `MessageActionsLook.Button(` is not counted.
- [ ] Give the tooltip allow entries the `.tooltip` kind (reason names ^zs51pw4).
- [ ] Filtered KeyEntryPointAuditTests run; full unit run.
#test #editorkit