# EStatusMenuLayout

ID: designkit.mac.status-menu-layout
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Lay out a menu bar menu with a header, body and footer.

## Capabilities
- Header and body — the caller supplies both regions.
- Footer — settings and quit items sit below a divider.
- Local preview — the example quit action does not terminate the app.

## Parameters, state and constraints
The host owns scrolling, menu presentation and the real quit route. This preview only changes local text.
