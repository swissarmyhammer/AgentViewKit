---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xmysm9p3w0xmhmhth72c1
  text: 'Research: EditorKit `EditorButton` with `.editorButtonCaptions(.hidden)` sets `.help(title)` and keeps the title as the label, so the footer buttons get the tooltip with no more code. `PreviewFixtures.elicitationSession` has the form request first and the URL request last; the unit tests use it with `ControlProbe`. The hosted test `SqueezedButtonHostedTests.aSqueezedRequestActionKeepsItsNameAsItsLabelAndItsTooltip` and the gallery `ButtonGalleryFixtures` show `ElicitationFooter`; their asserts (label and hint "Submit") stay true with hidden captions. `ElicitationURLConsentViewHostedTests` reads only the label of `elicitation-waiting`, so it stays true.'
  timestamp: 2026-12-05T10:57:56.020330+00:00
position_column: doing
position_ordinal: '8380'
title: 'Elicitation cards: the footer buttons and the waiting state show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. A state indicator shows only its symbol. The title or the state text is the tooltip (`.help`) and the accessibility label.

## What

Current look (gallery image `elicitation-form-light.png` of `HostedSnapshotTests`): the footer of the form shows "Cancel", "Decline" and "Submit", each with an icon and a caption. The URL card shows "Cancel", "Decline" and "Open in Browser", and in its waiting step "Cancel" and "Retry", with a spinner and the text "Waiting for <host> to finish".

- [ ] `Sources/AgentViewKit/Elicitation/ElicitationView.swift`, `ElicitationFooter.body`: the `HStack` of the three `EditorButton` gets `.editorButtonCaptions(.hidden)`. Keep `ElicitationView.cancelIdentifier`, `ElicitationView.declineIdentifier`, `ElicitationView.submitIdentifier`, the `.keyboardShortcut(.defaultAction)` of Submit and the cancel role of Cancel. Update the doc comment of `ElicitationFooter` ("A button with too little room hides its caption").
- [ ] `Sources/AgentViewKit/Elicitation/ElicitationURLConsentView.swift`, the `footer` property and `cancelButton(action:)`: the `HStack` gets `.editorButtonCaptions(.hidden)`, so Cancel, Decline, Open in Browser and Retry show only their icon. Keep `ElicitationURLConsentView.openIdentifier`, `retryIdentifier`, `declineIdentifier`, `cancelIdentifier`, and the accessibility label of Retry ("Open <server> in the browser again").
- [ ] `Sources/AgentViewKit/Elicitation/ElicitationURLConsentView.swift`, the `waiting` property: the waiting state shows only the `EditorProgressView`. Remove the `Text(waitingMessage)`. `waitingMessage` stays the accessibility label of the element `ElicitationURLConsentView.waitingIdentifier` and becomes its `.help` text.
- [ ] Not sure, ask the user before you do this subtask: the Cancel and the Decline button have symbols that look alike (an x and an x in a circle, `ElicitationView.cancelSymbol` and `ElicitationView.declineSymbol`). With no caption, the user can tell them apart only by the tooltip. The two have different effects for the agent (ACP `cancel` and `decline`). A possible answer is a different symbol for one of them in `Sources/AgentViewKit/Items/AgentSymbol.swift`.

Leave these out: the title of the card header (`ElicitationHeader`), the warning of a URL (`ElicitationURLConsentView.warningIdentifier`) and the browser failure text (`browserFailureIdentifier`). They are messages, not a state symbol with a name. Leave out the radio rows of `ElicitationFieldViews.swift` and the tab chips of `ElicitationTabChip.swift`: their text is the name of a choice or of a field.

## Acceptance Criteria

- [ ] In a form card and in a URL card with room for all captions, each footer button shows only its icon.
- [ ] Each footer button has its title (or its own accessibility label) as its accessibility label, and keeps its identifier. Return still submits the form.
- [ ] The waiting step of a URL card shows a spinner and no text. The element `elicitation-waiting` has the label "Waiting for <host> to finish".

## Tests

- [ ] New file `Tests/AgentViewKitTests/Elicitation/ElicitationFooterIconOnlyTests.swift`: lay out `ElicitationFooter(context:)` with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `ElicitationView.submitIdentifier` has the same width as the frame of a reference `EditorButton` with the same symbol, `look: .action` and `.editorButtonCaptions(.hidden)`. Do the same for `cancelIdentifier` and `declineIdentifier` with a reference button in their look. This fails before the change.
- [ ] The same file: the accessibility labels of the three buttons are "Cancel", "Decline" and "Submit".
- [ ] The same file: lay out an `ElicitationURLConsentView` of a URL mode request in its first step. The frame of `ElicitationURLConsentView.openIdentifier` has the icon-only width, and its label is "Open in Browser".
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window. No test opens a browser.
- [ ] Update the gallery images `elicitation-form`, `states-elicitation-tab` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`) and `floating-sign-in` (`GlassSnapshotTests.swift`) if they show a footer, and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first.
- [ ] Run `swift test --filter Elicitation`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.