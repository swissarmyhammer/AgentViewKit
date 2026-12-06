---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff8280
title: The header of a code block shows the icon of its language, not </>
---
## What

The user (2026-12-06, on an image of a `swift` code block in an agent message): "language presentation blocks really should use the language icon and not </>".

Now `CodeBlockHeader` in `Sources/AgentViewKit/Code/CodeBlockView.swift` always shows `Image(systemName: AgentSymbol.codeBlock)` (`chevron.left.forwardslash.chevron.right`, in `Sources/AgentViewKit/Items/AgentSymbol.swift`), whatever the language is.

The kit already bundles language icons: `Sources/AgentViewKit/Resources/LanguageIcons/*.svg` (Simple Icons, CC0), read by `StatusLineIcons.image(named:side:)` in `Sources/AgentViewKit/StatusLine/StatusLineEnvironment.swift`. The icon names and the file extensions of each language are in `StatusLineLanguages.builtin` in `Sources/AgentViewKit/StatusLine/StatusLineLanguages.swift` (for example `swift`, `shell` with `sh`, `bash`, `zsh`, `python` with `py`).

- [ ] Add `nonisolated static func iconName(language: String?, filename: String?) -> String?` to `CodeBlockView`. It gives the name of a bundled icon. Order: (1) the extension of `filename`, through the `detectExtensions` of `StatusLineLanguages.builtin`; (2) the fence language, lowercased, when it is an icon name (`swift`) or an extension of a language (`sh`, `py`, `ts`, `rs`); (3) `nil`. Add the fence names that are not extensions: `bash`, `zsh`, `console` and `shell-session` → `shell`, `objective-c` → `objc`, `c++` → `cpp`, `golang` → `go`.
- [ ] In `CodeBlockHeader`, show the language icon (`StatusLineIcons.image(named:side:)`, a template image in the color of the title) in the same `symbolColumn()` when `iconName` gives a name. Show `AgentSymbol.codeBlock` only when it gives `nil` (plain text, or a language with no icon). The icon stays hidden from VoiceOver, as now.
- [ ] Give the icon name to the flat-row chrome: change `TranscriptChromeLine.codeBlockHeader(title:)` in `Sources/AgentViewKit/Thread/TranscriptRowNode.swift` to carry the icon name too. Set it in `codeBlock(_:language:title:)` in `Sources/AgentViewKit/Thread/TranscriptRowChrome.swift`, and draw it in the `.codeBlockHeader` case of `Sources/AgentViewKit/Thread/TranscriptFlatRow.swift`, so the static row shows the same icon as the live row.

## Acceptance Criteria

- [ ] `CodeBlockView.iconName(language: "swift", filename: nil)` is `"swift"`, and `iconName(language: "bash", filename: nil)` is `"shell"`.
- [ ] `iconName(language: nil, filename: "main.py")` is `"python"`, and the extension of the file name wins over the fence language.
- [ ] `iconName(language: nil, filename: nil)` and `iconName(language: "text", filename: nil)` are `nil`, so these blocks keep the `</>` symbol.
- [ ] For each name that `iconName` can give, `StatusLineIcons.image(named:)` gives an image (no name without a bundled SVG).
- [ ] A `swift` code block shows no element with the `</>` symbol, and a plain text block still shows it.
- [ ] The flat chrome line of a `swift` code block carries the icon name `swift`.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Code/CodeBlockLanguageIconTests.swift`: parameterized tests of `CodeBlockView.iconName(language:filename:)` for the cases above. Add a test that each name it gives for all fence names in its alias table and all `detectExtensions` has an SVG in the bundle (`StatusLineIcons.names` contains it).
- [ ] In the same file, a layout test with `ControlProbe` (see `Tests/AgentViewKitTests/Helpers/ControlProbe.swift`) or `StyleViewHost`, which checks that the header of a `swift` block draws the language icon and not the `</>` symbol. This can be done, for example, by giving the icon image an accessibility identifier such as `code-block-language-icon` that the test reads. The test must fail on the current code.
- [ ] Update `Tests/AgentViewKitTests/Thread/TranscriptChromePictureTests.swift`, which builds `.codeBlockHeader(title: "swift")`, to the new case with the icon name.
- [ ] `swift test` passes with no failure.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.