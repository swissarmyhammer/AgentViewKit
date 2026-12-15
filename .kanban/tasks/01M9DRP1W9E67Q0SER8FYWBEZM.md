---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffa580
title: StatusLineModel takes the host's FolderWatcher (required); defaultFolderWatcher goes
---
Coordinator (2026-12-09), the user's decision "one shared watcher": Router found FOUR FolderWatcher() instances in one app process (ACPAgent HostFolderWatcher.shared, AgentViewKit StatusLineModel.defaultFolderWatcher, Kanban KanbanHost.shared, Multitool FilesGraph.processWatcher), each its own FSEvents stream. Work: StatusLineModel (and any other AgentViewKit type that makes or defaults a FolderWatcher) takes the host's FolderWatcher as a REQUIRED init parameter; remove `defaultFolderWatcher` (no default: a default lets packages make their own with no error). Named break for TestudoApp: build on a branch, do NOT push to main; it merges in the coordinator's watcher window; send TestudoApp the migration (one line: pass HostFolderWatcher.shared / the host's watcher). Update docs, the demo app, tests (fixtures pass a watcher with a fake service). #refactor #break