---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vtfksre2vpkzcvab71zph8
  text: Closed as already done (2026-12-14). Package.resolved and IntegrationTests/Package.resolved on main both pin mlx-swift at 6ba624b30bf0f555660fb08c0e35912f38d9d485 (branch stable). Nothing left to change; the pin move landed with earlier pin commits.
  timestamp: 2026-12-15T03:03:35.992124+00:00
position_column: done
position_ordinal: ffffffffffc880
title: Move the mlx-swift pin to 6ba624b3 (note 40), with a full run
---
The tracked Package.resolved files (root and IntegrationTests, since 5d6c493d) pin mlx-swift at 42565652. The family fork `swissarmyhammer/mlx-swift` `stable` is 6ba624b30bf0f555660fb08c0e35912f38d9d485 (note 40 in /tmp/sah-shared/NOTES-for-lanes.md). It removes the 117 `-Wc++17-extensions` warnings of the Metal headers, which the unit run prints today. Run `swift package update mlx-swift` in the root and in IntegrationTests, make a clean build (only the one "missing creator for mutated node" line may remain), run the full unit run, and commit both files with the result. #build