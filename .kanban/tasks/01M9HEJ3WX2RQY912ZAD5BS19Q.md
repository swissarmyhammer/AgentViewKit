---
assignees:
- claude-code
position_column: todo
position_ordinal: a580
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