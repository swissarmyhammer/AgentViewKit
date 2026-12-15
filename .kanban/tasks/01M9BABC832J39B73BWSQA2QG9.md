---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9980
title: 'Remove StatusLineModel.keepingMarkerErrors: FolderWatch keeps the marker error through a restart'
---
FolderWatch main 33b82eb (^qr06x3e, 2026-12-08): a stream restart keeps the marker error of a folder that is not live, so `stateChanges()` no longer flips failure → nil → failure. AgentViewKit's workaround `StatusLineModel.keepingMarkerErrors(of:in:)` (main 63ca8c9d) is then not needed, and it has a known limit (a short `.live` can be missed). At the FolderWatch pin move to 33b82eb or later: delete keepingMarkerErrors and the `markerErrors` map, read `watched.state` directly, keep the restart test but drive it with FolderWatch's own behavior (GivenFolderEvents.refuseMarkers(with:)), and update the doc of `StatusLineWatchState.notWatched(markerError:)` and ARCHITECTURE.md. #cleanup