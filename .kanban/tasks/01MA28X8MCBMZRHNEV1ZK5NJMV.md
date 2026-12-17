---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffec80
title: 'Gallery back to EditorKit''s real-window ReviewGallery: remove InProcessCapture (cacheDisplay), style rule 9'
---
EditorKit style rule 9 (user, 2026-10-28): never a custom renderer, layer-tree renderer, ImageRenderer, cacheDisplay or any other offscreen bitmap; only the real window proves what the app shows. ScreenshotTests/Tests/ScreenshotTests/InProcessCapture.swift (commit 74ef5fbd, 2026-12-16) shadows ReviewGallery.record with cacheDisplay(in:to:), added so the gallery needs no Screen Recording permission. Remove it and use EditorKit's real-window ReviewGallery (also FileIconGalleryFixtures if it draws offscreen). Until then every gallery picture sent carries "offscreen capture: glass not composited". The permission question (no machine permissions for tests; gallery pictures draw in process) was the reason it came in: coordinate with the coordinator how real-window capture runs without a new permission before removing. Same priority as the pixel-test audit (gb9nw8g): after the pin push and the gauge. #tests #gallery