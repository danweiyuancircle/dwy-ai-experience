# EToggle

ID: designkit.mac.toggle
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Express an immediate Boolean preference using a native switch.

## Capabilities
- Usage — Use style: .checkbox for a check box.
- Binary setting — binds to a Bool and uses the native switch style.
- Accessible title — the title is the accessibility name; hide the visual label with labelsHidden when needed.
- Rich title — accepts LocalizedStringResource or a Text that keeps bundle and verbatim semantics.

## Parameters, state and constraints
Binding is selection, not proof of remote persistence. Preserve an accessible label even when labelsHidden is used.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
