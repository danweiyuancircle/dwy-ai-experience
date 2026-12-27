# EProgress

ID: designkit.mac.progress-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.0.0

## Purpose
Display determinate or indeterminate external task progress and explicit actions.

## Capabilities
- Inline waiting — EProgress() shows a spinner. Add a title for context.
- Task progress — Pass a fraction in 0...1 for a progress bar. Use hint for details and actions for additional controls.
- Local loading — .eProgressView blocks only its host. Use it on a section that cannot be edited while updating. The local card shows an accent ring and adds a percentage for known progress.
- Window loading — Add scope: .window on the window root only when the whole window must wait.
- Cancellation — onCancel requests cancellation once. Keep the task visible until cleanup finishes.

## Parameters, state and constraints
Validate finite fractions in 0...1 with EProgressValue. Requesting cancellation is not completion; the fixture waits for a separate confirmation and starts no real task.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
