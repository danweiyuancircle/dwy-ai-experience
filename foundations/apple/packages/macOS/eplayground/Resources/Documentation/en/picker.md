# EChoicePicker

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 4.1.0

## Purpose
Present a small set of mutually exclusive choices directly on screen.

## Capabilities
- Theme — Segments inherit the theme size and tint. An explicit actionControlSize takes precedence. macOS draws the actual height and corners.
- Segments — Use .segmented to display short labels side by side.
- Radio buttons — The .radioGroup example shares the same binding. Use .inline for an inline list.

## Parameters, state and constraints
Each tag must be stable and match the binding type. Use EDropdown for every dropdown selection.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
