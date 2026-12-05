---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m92xs4g6nhrdvn8qntjsq3pm
  text: 'Research: EditorKit `EditorButton` (EditorButtonParts.swift) sets `.help(title)` while the caption is hidden, so the tooltip of each button is its title with no more code. A busy button keeps its symbol in the layout at zero opacity and draws the spinner over it, so an icon-only button keeps its size while busy. `ConnectionModel.canLogout` is true when the agent lists one or more methods, so `PreviewFixtures.authConnection(methods: [agentAuthMethod])` shows the Sign Out row. The unit tests compare the button width with a reference icon-only `EditorButton` in the action look. A new hosted test (`whileSigningInTheIconOnlySignInButtonKeepsItsFrame`) compares the frame before and during a held sign-in.'
  timestamp: 2026-12-05T11:00:12.934079+00:00
position_column: doing
position_ordinal: '8780'
title: 'Sign-in card of the thread bar: the buttons show only their icon'
---
The user (2026-12-04): "icon -- great -- do just the icon -- the icon+text is another needless inconsistency". The user, on which controls: "buttons and state icons".

The rule: a button shows only its icon. The title is the tooltip (`.help`) and the accessibility label.

## What

File: `Sources/AgentViewKit/Connections/AgentAuthView.swift`, type `AgentAuthView`. `AgentThreadView.floatingControls` shows it above the composer through `AgentLoginPrompt` (`Sources/AgentViewKit/Connections/AgentLoginPrompt.swift`), so it is a bar of the conversation view.

Current look (gallery images `bottom-bar-buttons-light.png` and `sign-in-card-signing-in-light.png` of `HostedSnapshotTests`, `floating-sign-in-light.png` of `GlassSnapshotTests`, `screens/sign-in-light.png`): each method row shows the button "Sign In" (or "Run" for a terminal method), and the card shows "Sign Out" and, after a sign-in that needs a new connection, "Reconnect". Each button shows an icon and a caption.

- [ ] `AgentAuthView.actionButton(_:systemImage:operation:accessibilityLabel:identifier:call:)`: the `EditorButton` gets `.editorButtonCaptions(.hidden)`. This one function makes the Sign In, the Run, the Sign Out and the Reconnect button.
- [ ] Keep each identifier (`AgentAuthView.signInIdentifier(for:)`, `runIdentifier(for:)`, `signOutIdentifier`, `reconnectIdentifier`) and each accessibility label ("Sign in with <method>", "Run <method>", "Sign out of the agent", "Reconnect to the agent").
- [ ] The busy state: the button shows a spinner over the room of its icon while its call runs (`isBusy`). Make sure that the icon-only button keeps its size while it is busy.
- [ ] The tooltip: EditorKit shows the caption as the tooltip while the caption is hidden. Make sure that the tooltip of each button is its title ("Sign In", "Run", "Sign Out", "Reconnect").
- [ ] Not sure, ask the user before you do this subtask: the Sign In button stands in the row of a method, next to the name of the method, so the icon alone is clear there. The Sign Out and the Reconnect button stand alone in their row. If the user wants a caption to stay on one of them, keep it only there.

Leave out the title of the card ("Sign in to the agent" with its symbol), the method names and the failure texts: they are headings and messages, not buttons or state symbols.

## Acceptance Criteria

- [ ] In a wide card, each of the four buttons shows only its icon, and its frame has the width of an icon-only button in the action look.
- [ ] Each button keeps its identifier and its accessibility label.
- [ ] A button whose call runs shows the spinner, and its frame is the same as before the call.

## Tests

- [ ] New file `Tests/AgentViewKitTests/Connections/AgentAuthViewIconOnlyTests.swift`: lay out `AgentAuthView(connection: PreviewFixtures.authConnection(methods: [PreviewFixtures.agentAuthMethod]))` with `ControlProbe` (`Tests/AgentViewKitTests/Helpers/ControlProbe.swift`, a window that is never ordered in). The frame of `AgentAuthView.signInIdentifier(for:)` has the same width as the frame of a reference `EditorButton` with the same symbol, `look: .action` and `.editorButtonCaptions(.hidden)`. This fails before the change.
- [ ] The same file: the accessibility label of the button is "Sign in with <method name>".
- [ ] The same file: the same width check for `AgentAuthView.signOutIdentifier`, in a connection state that shows the Sign Out row.
- [ ] No test reads source text or docs. No test has a sleep, a poll, a retry or a clock. No test shows a window. No test starts a real sign-in.
- [ ] Update the gallery images `bottom-bar-buttons`, `sign-in-card-signing-in` (`ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift`), `floating-sign-in`, `floating-sign-in-reduce-transparency` (`GlassSnapshotTests.swift`) and the `sign-in` review screen, and look at them in light and in dark. Run `swift package update` in `ScreenshotTests` first. Run `swift test --filter AgentAuth`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.