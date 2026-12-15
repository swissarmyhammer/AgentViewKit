---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vtfpzbrha3638kzg47c32f
  text: 'Closed (2026-12-14): main already pins FolderWatch 3eb80250, which contains 8b999c7b (checked with merge-base --is-ancestor in ../FolderWatch), in Package.resolved and IntegrationTests/Package.resolved (commit 739a3e8d). The wip/8aqqfdm-folderwatch-pin branch holds only the parked 2564112 pin, which is older than what main has. The broadcast of the commit id is moot after the window. Test follow-up for the one-marker-per-add contract is covered by the runs on 3eb80250.'
  timestamp: 2026-12-15T03:03:39.243877+00:00
- actor: claude-code
  id: 01m9w13c110qcygewddkeg3nct
  text: 'Correction (2026-12-14): the test follow-up was needed after all. With FolderWatch b9f32a94 a live folder keeps its proof when another folder is added, so StatusLineWatchTests.theStateFollowsAStreamChangeThatAnotherReceiverCauses (which waited for notWatched) would hang. It is now aLiveFolderStaysLiveWhenAnotherReceiverAddsAFolder, and the gate probe waits on a dispatch thread. Commit 8587e2de (together with the family pin move). Branch wip/8aqqfdm-folderwatch-pin is tagged archive/8aqqfdm-folderwatch-pin and deleted locally.'
  timestamp: 2026-12-15T04:59:14.849972+00:00
position_column: done
position_ordinal: ffffffffffca80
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