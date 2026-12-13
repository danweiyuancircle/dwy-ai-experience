# EToast

ID: designkit.mac.toast
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Display a single nonblocking message without buttons.

## Capabilities
- Status — neutral by default, success, warning or error.
- Icon — systemImage overrides the SF Symbol without changing the tone.
- Replacement — each call replaces the previous message and restarts the two-second timer.

## Parameters, state and constraints
Attach .eToast(toast) once to the root and call toast.show or toast.show(verbatim:) for runtime text. Hover, focus and VoiceOver pause expiry. The page owns persistent content and actions.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
