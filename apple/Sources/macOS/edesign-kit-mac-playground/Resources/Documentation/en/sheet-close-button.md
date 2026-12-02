# ESheetCloseButton

ID: designkit.mac.sheet-close-button
Module: DesignKitMac
Platform: macOS 26.0+
Package: 0.11.0
API available since: AppleAppKit 0.14.1

## Purpose
Dismiss a sheet with a compact, accessible close button.

## Capabilities
- Hit target — a native circular button uses the theme’s extra-large control size by default.
- Keyboard and accessibility — the button supports Escape and a localized accessibility label.

## Parameters, state and constraints
Supply the localized label and a closure that dismisses the sheet. The host owns the presentation state.
