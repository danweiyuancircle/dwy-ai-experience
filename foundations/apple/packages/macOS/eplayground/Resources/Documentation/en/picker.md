# ESegmented

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.1

## Purpose
Present a small set of mutually exclusive choices directly on screen.

## Capabilities
- Theme — Standard segments are 36 pt tall on macOS and inherit the accent color.
- Selection — Use ESegmented with a selection binding and short labels tagged with stable values.
- Motion — The selection background slides between segments. Let the control manage the animation.

## Parameters, state and constraints
Use .eSegmentDisabled() on a tagged option and .disabled(true) on the entire control. Each tag must be stable and match the binding type. Use EDropdown for every dropdown selection.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
