---
assignees:
- claude-code
position_column: todo
position_ordinal: '8880'
title: 'Scroll to Top of the transcript (firstKeys: Home, g g, Meta-<)'
---
Lane B (2026-12-08) bound Scroll to Bottom to StandardChords.lastKeys at the transcript scope. No Scroll to Top verb exists, so firstKeys stays free there (Home goes on to nav.firstSibling). A verb needs: a case of AgentCommandVerb, title "Scroll to Top" in the catalog, a symbol (and SymbolConceptTests entry), a View menu place beside Scroll to Bottom, group navigate, availability, and a rule for the history that Load Earlier did not load (scroll to the first loaded row, or load all first). Then add `.scrollToTop: AgentVerbKeys(scope: .transcript, tables: [StandardChords.firstKeys])` in AgentKeymap.defaultKeys. Note: firstKeys Vim is the sequence `g g`; AgentCommandRegistration.bindSecondaryKeys already binds KeySequence(canonical:). #feature