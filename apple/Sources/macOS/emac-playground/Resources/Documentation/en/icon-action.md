# EIconAction

ID: designkit.mac.icon-action
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Use a named icon action when surrounding context makes its purpose clear.

## Capabilities
- Content icon actions are transparent at rest and on hover. Keyboard focus and press provide feedback. Use `.eIconActionStyle(.bordered)` for a persistent background. In centered progress views, place Cancel below the status.
- Symbol or custom icon — systemImage, a ViewBuilder icon or a Text title with an icon.
- Role and busy — destructive role and isBusy behave like EButton.
- Accessible title — the required title is the accessibility name even though only the icon is visible.

## Parameters, state and constraints
Provide a meaningful title for VoiceOver and help. SF Symbols and custom image labels remain caller owned.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
