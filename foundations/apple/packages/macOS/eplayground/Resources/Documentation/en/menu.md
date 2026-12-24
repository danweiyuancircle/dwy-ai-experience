# EDropdown

ID: designkit.mac.menu
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## Purpose
Use one dropdown for single selection, multiple selection or commands.

## Capabilities
- Single selection — Bind a value and provide EDropdownOption values. The optional example includes a nil option and a removable choice.
- Multiple selection — Bind a Set. Select the same option again to remove it.
- Commands — Declare EAction items, groups and nested EDropdown menus. Open Mixed menu, More actions, then Appearance.
- Split trigger — primaryAction runs the main command. The indicator opens alternatives.
- Icons — Pass a Lucide name to systemImage. Provide an accessibility label for icon-only triggers.

## Parameters, state and constraints
Keep option values unique. Removing an option leaves the binding unchanged. This demo uses local state. Bind to persistent state for selection across launches. Closing a menu must not run a command.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
