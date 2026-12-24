# EAction

ID: designkit.mac.action
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## Purpose
Declare a command inside EDropdown.

## Capabilities
- Label — Use a localized title and optional Lucide icon.
- Role — The disabled command stays visible. The destructive command resets the example counter.

## Parameters, state and constraints
Execute work only in the action closure. For persistent selection use the selection binding on EDropdown.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
