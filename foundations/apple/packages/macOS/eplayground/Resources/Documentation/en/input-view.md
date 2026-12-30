# EInput

ID: designkit.mac.input-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## Purpose
Edit plain text or a masked password. Clear the value without submitting.

## Capabilities
- Input mode — Plain text by default. Use type: .password for a masked SecureField.
- Clear button — Appears only when the field is focused and contains text. Clearing keeps focus in the field. Set showsClearButton: false to hide it.
- Title as placeholder — the title is both placeholder and accessibility name.
- Rich title — accepts LocalizedStringResource or Text.

## Parameters, state and constraints
No trim, case conversion, history or business validation occurs. The fixture displays the plain text submission count; marked text must remain intact.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
