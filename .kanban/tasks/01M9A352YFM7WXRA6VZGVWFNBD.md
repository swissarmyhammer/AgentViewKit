---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9cavgx6gesk68n7x091739c
  text: 'Coordinator (2026-12-09): does not wait for the user: title "Scroll to Top" (title case, as "Scroll to Bottom"), in the View menu and the palette, as a command. KEY: NOT Home and NOT ⌘↑, by the user''s decisions: Home/End are always first/last ITEM (they move the focus and scroll), and at a list scope ⌘↑ is Enclosing (drill out; "drill wins, panes otherwise"). Scroll to Bottom has no key since lane B (End = last item). So Scroll to Top has NO key, the pair is consistent; menu + palette only. Start after the lanes that run now.'
  timestamp: 2026-12-09T02:41:52.550747+00:00
position_column: done
position_ordinal: ffffffffff9d80
title: 'Scroll to Top of the transcript (firstKeys: Home, g g, Meta-<)'
---
Lane B (2026-12-08) bound Scroll to Bottom to StandardChords.lastKeys at the transcript scope. No Scroll to Top verb exists, so firstKeys stays free there (Home goes on to nav.firstSibling). A verb needs: a case of AgentCommandVerb, title "Scroll to Top" in the catalog, a symbol (and SymbolConceptTests entry), a View menu place beside Scroll to Bottom, group navigate, availability, and a rule for the history that Load Earlier did not load (scroll to the first loaded row, or load all first). Then add `.scrollToTop: AgentVerbKeys(scope: .transcript, tables: [StandardChords.firstKeys])` in AgentKeymap.defaultKeys. Note: firstKeys Vim is the sequence `g g`; AgentCommandRegistration.bindSecondaryKeys already binds KeySequence(canonical:). #feature