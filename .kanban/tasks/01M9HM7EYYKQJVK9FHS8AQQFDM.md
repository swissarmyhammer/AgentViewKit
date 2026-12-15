---
assignees:
- claude-code
position_column: doing
position_ordinal: '8580'
title: Pin FolderWatch 8b999c7b (one marker and one rescan per added folder), after the step 5 window
---
## Why
folderwatch-5a (2026-12-10): FolderWatch main 8b999c7b8f44b381cda6d56de6dc8a1cde474f5b. Adding a folder now costs one marker and one rescan.

## When
After the step 5 window (folderwatch-5a). Not before.

## Do
- [ ] Move the FolderWatch pin to 8b999c7b (or newer main) in ./Package.resolved and IntegrationTests/Package.resolved. Only that pin.
- [ ] Find each test that waits for a `.live` batch on one folder after ANOTHER folder is added (grep Tests and IntegrationTests for `.live` with a second folder add, for example in StatusLineWatchTests). Change it to the new contract (one marker and one rescan per add). Read FolderWatch's DocC at 8b999c7b for the exact contract.
- [ ] Note: AgentViewKit's fake is now `RuledStartEvents` (it replaced RefusingThenAcceptingEvents in ^8b2yesr). Check that it compiles and acts the same.
- [ ] Full unit run and full hosted run.
- [ ] Send the main commit id to swissarmyhammer-f0, kanbanviewkit-15, snapshotviewkit-97, testudoapp-a4 and folderwatch-5a.
#build #folderwatch