---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffa780
title: 'Shared watcher: review gaps of the status line watcher break (fywbezm)'
---
From the review of fywbezm (2026-12-09), not blocking: docs — a host-made `StatusLineModel(folderWatcher: nil)` ignores `.statusLineFolderWatcher` (say so in the init doc); each other window (WindowGroup/Window/Settings) needs its own `.statusLineFolderWatcher(_:)` (README host section); watcher → nil in the environment keeps the old watcher (document or change); a host model made with watcher X is switched to the environment's Y by `use()` (document). Tests — `EnvironmentValues().statusLineFolderWatcher == nil`; StatusLineView's and StatusBarItems' default models come from `viewModel()` (no kit-made watcher); an A → B switch on a view model; warned, then a watcher arrives, then it is taken; `StatusLineWatcherWarning.shared` is one instance. Nits — demo `folderWatcher` as @State/static; mark StatusLineFollow/StatusLineFolderFollow "internal for tests"; the warning doc: say os_log `.warning`. #nit #test