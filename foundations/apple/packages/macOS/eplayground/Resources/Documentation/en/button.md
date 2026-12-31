# EButton

ID: designkit.mac.button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## Purpose
Trigger an explicit action with native primary, secondary, plain, destructive, busy and disabled semantics.

## Capabilities
- Content toolbar — apply `.eControlPlacement(.contentToolbar)` to an inline action group for borderless secondary buttons. Try adding, refreshing and toggling the star. Change the preview accent to compare primary and destructive actions.
- Label — pass a title for text, add systemImage for an icon and text, or set iconOnly to true to show only the icon. The title remains the accessibility name and tooltip.
- Emphasis — text and labeled buttons default to secondary and follow the system style. Use primary for the main action. Standard icon-only buttons in content and sheet headers use colors.hover on hover and colors.pressed while pressed. The star is an independent native Toggle.
- Role — ButtonRole.destructive switches the tint to the danger color.
- Busy — shows a small spinner and disables this button. For a systemImage button, the spinner replaces the icon and keeps the button size stable.
- Async action — pass an async closure and the button spins, ignores repeated clicks and recovers when the action returns.
- Custom label — a ViewBuilder label accepts Lucide SVGs or images; icon-only labels need an accessibility name.

## Parameters, state and constraints
Async actions handle their own failure feedback; use isBusy when several entries share one state. Busy blocks only this button; the fixture increments a local count.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
