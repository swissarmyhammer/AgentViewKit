---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vtfja3hqjmh39mx2gype84
  text: 'Closed as obsolete (2026-12-14). main already holds the family past the ids this card names: Extras 5d4aa483 (descends from 6614ca16), Router 7baaad22, CodeContext a7b58c9c, Multitool f1847a57, ACPClient 51cbf537, Marketplaces a05fa625, ACPAgent 9b3aee44, in both Package.resolved and IntegrationTests/Package.resolved. The step 5 window is long past, and each package''s current main is what is pinned (or newer than its local main head for none). Nothing to move.'
  timestamp: 2026-12-15T03:03:34.467109+00:00
position_column: done
position_ordinal: ffffffffffc780
title: 'Family pin move: Extras 6614ca16+ with ACPClient, Marketplaces, Router, CodeContext, Multitool as ONE set (step 5 window)'
---
## Why
AgentViewKit keeps Extras 3c82ed2e, Router 3c9e5138, CodeContext 8847eedd, Multitool d9c7725e, ACPClient aa4d544c and Marketplaces f73bcde8 (^gjkm73w). The newer Extras 6614ca16 breaks ACPClient aa4d544c (`SAHGraphQLEndpoint` lacks `nameHints`) and Marketplaces f73bcde8 (`MarketplaceNounAliases.swift:59:20: extra arguments at positions #3, #4`). Router 9156ebc4, CodeContext d947a155 and Multitool 984ead5b need that newer Extras.

## When
Coordinator order (2026-12-10): do NOT start before the step 5 window, when ACPClient, Marketplaces and the other family packages give ONE set of ids (shared file step5-id-round.md). Then move all of them in one commit.

## Do
- [ ] Read step5-id-round.md for the one set of ids.
- [ ] Move all family pins in ./Package.resolved and IntegrationTests/Package.resolved.
- [ ] Fix AgentViewKit compile errors only (never another repo).
- [ ] Full unit run and full hosted run.
- [ ] Send the id and the pin list to swissarmyhammer-f0, kanbanviewkit-15, snapshotviewkit-97, testudoapp-a4.
#build