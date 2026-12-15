---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9gfwj5gcj1m4hpwpm650413
  text: 'Lane "buttons" picked this up. Plan: `PromptEditorLink.disconnect(owner:)`; the editor disconnects on disappear only while it is still the connected owner, so a new editor that connected first keeps its link.'
  timestamp: 2026-12-10T17:26:47.216776+00:00
- actor: claude-code
  id: 01m9gjqdn757j8wnpegkvvgvx9
  text: |-
    ### implement — changed
    - evidence: commit d53e6a0b. `PromptEditorLink.connect(owner:…)` and `disconnect(owner:)`; EditorKitPromptEditor connects in body and on appear, and disconnects on disappear only while it is the owner. PromptEditorLinkTests (2) pass locally.
  timestamp: 2026-12-10T18:16:24.487832+00:00
position_column: done
position_ordinal: ffffffffffb680
title: 'Composer: disconnect PromptEditorLink when the editor goes away'
---
Review of ^vwbnk6s, NIT. In EditorKitPromptEditor.swift, `context.link?.connect(...)` in `body` connects the PromptInputView's `@State` link to the editor's model, and nothing disconnects it. If a host's editor builder stops showing EditorKitPromptEditor (for example, it swaps to a custom editor), `newestText` and `canSubmit` go on reading the old EditorModel, so Send Message's availability follows a dead editor. Nothing in the kit swaps editors today, so this is latent. Disconnect it on disappear, or hold the model weakly, and add a test. #composer