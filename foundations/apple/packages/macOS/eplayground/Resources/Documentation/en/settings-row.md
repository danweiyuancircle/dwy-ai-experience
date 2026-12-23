# ESettingsRow

ID: designkit.mac.settings-row
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Pair a label and explanation with a native setting control.

## Capabilities
- Usage — Use value for read-only text, isOn for toggles, action for navigation and control for a custom view.
- Title and detail — a title with optional secondary detail text.
- Trailing control — any control (switch, picker, button) placed on the trailing side.
- Natural growth — long text wraps and the row grows instead of truncating.

## Parameters, state and constraints
The row adapts to narrow space without a fixed height. The caller owns selection and persistence; the row adds no tap or navigation behavior.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
