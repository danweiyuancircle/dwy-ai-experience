# ESettingsGroup

ID: designkit.mac.settings-row
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## Purpose
Group standard and custom ESettingsRow items with automatic dividers, insets and corners.

## Capabilities
- Standard rows — Use picker, toggle, input, slider or value. The picker uses EDropdown and accepts one value or a Set.
- Commands — Use navigation, action or destructive when the entire row should respond.
- Custom content — Use custom with a title for a trailing control or supply a complete row with custom { … }.

## Parameters, state and constraints
Supply each title once. The group draws separators. Bind values to the host settings for persistence.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
