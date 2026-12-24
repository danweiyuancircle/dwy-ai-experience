# EStatusMenuRow

ID: designkit.mac.status-menu-row
Module: EMacKit
Platform: macOS 26.0+
Package: 4.1.0

## Purpose
Provide a compact action or submenu entry in a status menu.

## Capabilities
- Selection — a one-line action or a title with a subtitle shares the theme’s typography and hover feedback.
- Submenu — use `eStatusMenuSubmenu` for panels with sliders or previews. Nest `EDropdown` for ordinary commands.

## Parameters, state and constraints
The host supplies the action, selection and any shortcut binding. The example updates a local choice displayed in the row.
