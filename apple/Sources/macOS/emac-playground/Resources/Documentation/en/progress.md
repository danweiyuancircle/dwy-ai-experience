# EProgress

ID: designkit.mac.progress
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Display determinate or indeterminate external task progress and explicit actions.

## Capabilities
- Usage — Use onCancel to request cancellation once. Use .eProgress for blocking tasks.
- Determinate progress — EProgressValue accepts only finite values within 0 to 1.
- Indeterminate progress — a nil fraction shows an indeterminate indicator.
- Explicit actions — pass onCancel for cancellation and actions for other controls.

## Parameters, state and constraints
Validate finite fractions in 0...1 with EProgressValue. Requesting cancellation is not completion; the fixture waits for a separate confirmation and starts no real task.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
