---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9w2hqh0pxgh09nemzt73c7a
  text: |-
    ### implement — changed (item 3 open)
    Commit 0393d563: item 1 (Share shows the picker at the key window while the scope view is in no window; only an app with no window fails; alert text updated), item 2 (AttachmentDrag.canDrag + tests), item 4 (all failed Opens in one alert; plural title), item 5 (AttachmentDocument.makeWrapper keeps the file name; test), item 6 (README migration note). Unit tests pass.
    Open: item 3, a hosted test of the real Edit > Copy route. I tried `copy:` along the responder chain with `.commandKeyRouting()` in the window: the WindowCommandResponder is in the chain, but it answers only while the role walk of the router reaches a binding, and the harness window is never the key window (`isKeyWindow` false even after a click), so `tryToPerform` and `NSApp.sendAction` return false. Needs a harness way to make the window key (EditorKit EditorTestSupport), or a different seam. Reverted my attempt.
  timestamp: 2026-12-15T05:24:33.952888+00:00
- actor: claude-code
  id: 01m9wn7fq177mbt14254q7tabg
  text: 'Item 3 (real Edit > Copy tests): editCopyWithTheFocusOnAChipCopiesItsFile and the two text-view tests pass on mini-01 (commit d8ed47d6; the chip test needed .commandKeyRouting() so the window responder is in the chain). Items 1, 2, 4, 5, 6 of this card are not done, so the card stays open.'
  timestamp: 2026-12-15T10:51:01.217452+00:00
- actor: claude-code
  id: 01m9wpm3a72w2hr7emyk7p82ra
  text: 'Status checked against the code: all six items are done. 1 Share picker falls back to the key window (0393d563, test aShareWithNoWindowAtTheScopeShowsThePickerAtTheKeyWindow); 2 AttachmentDrag.canDrag + tests (0393d563); 3 real Edit > Copy hosted tests: chip, text view keeps copy, no file copied from a text view (495a8f8e, d8ed47d6, green on mini-01), plus Command-C on a message runs Copy Message and Command-C with selected text copies it (b1c81be3, d8ed47d6); 4 all failed Opens in one alert (0393d563, tests severalFailedOpensShowAllTheFailedFiles and theAlertOfSeveralFailedOpensCountsTheFiles); 5 AttachmentDocument.makeWrapper keeps the file name (0393d563, test in AttachmentDragTests); 6 README migration note for MenuPlacement? (0393d563). The earlier comment "items 1, 2, 4, 5, 6 not done" was wrong; they landed in 0393d563. Closing.'
  timestamp: 2026-12-15T11:15:23.079433+00:00
position_column: done
position_ordinal: ffffffffffd080
title: 'Thread and attachment commands: review nits of 9e299173 (Share alert timing, drag of non-files, a real Edit > Copy test, many Open failures, folder save names)'
---
Review of ^twkd2yt (NITs; the blockers are fixed in that lane).
1. AgentAttachmentScope.swift:196 and AttachmentFileService.swift:168: the Share failure alert is on the same scope view whose missing window caused the failure. It shows later, telling the person to "Scroll the file into view". Show it where it can show at that moment.
2. AttachmentDrag.swift:5-10: the drag gives any `attachment.url`, including a non-file URL and the missing file of BlobResourceView's `.failed` chip (BlobResourceView.swift:50). Drag only existing local files. Fix the doc, and add a test.
3. There is no test of the real Edit > Copy route: `copy:` sent through the responder chain (EditorKit EditMenuAction), proving that a focused text field keeps ⌘C and that Copy Tool Call runs through the role. Add hosted tests.
4. AttachmentFileService.swift:150 keeps only the last failure when several Opens fail. Show all of them, or a count.
5. Show that the multi-file folder save writes each file under its own name (`fileExporter(documents:)` gets no file names), and add a test.
6. `AgentAttachmentVerb.menu` changed to `MenuPlacement?` (a public API change): note it in the README migration notes. #hig #commands