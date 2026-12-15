---
assignees:
- claude-code
position_column: todo
position_ordinal: '9980'
title: 'Thread and attachment commands: review nits of 9e299173 (Share alert timing, drag of non-files, a real Edit > Copy test, many Open failures, folder save names)'
---
Review of ^twkd2yt (NITs; the blockers are fixed in that lane).
1. AgentAttachmentScope.swift:196 and AttachmentFileService.swift:168: the Share failure alert is on the same scope view whose missing window caused the failure. It shows later, telling the person to "Scroll the file into view". Show it where it can show at that moment.
2. AttachmentDrag.swift:5-10: the drag gives any `attachment.url`, including a non-file URL and the missing file of BlobResourceView's `.failed` chip (BlobResourceView.swift:50). Drag only existing local files. Fix the doc, and add a test.
3. There is no test of the real Edit > Copy route: `copy:` sent through the responder chain (EditorKit EditMenuAction), proving that a focused text field keeps ⌘C and that Copy Tool Call runs through the role. Add hosted tests.
4. AttachmentFileService.swift:150 keeps only the last failure when several Opens fail. Show all of them, or a count.
5. Show that the multi-file folder save writes each file under its own name (`fileExporter(documents:)` gets no file names), and add a test.
6. `AgentAttachmentVerb.menu` changed to `MenuPlacement?` (a public API change): note it in the README migration notes. #hig #commands