# ECardGrid

ID: designkit.mac.card-grid
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## Purpose
Arrange device summaries or app icons in columns that adapt to the available width.

## Capabilities
- Summary grid — `ECardGrid(.summary)` places the icon beside the title and detail for devices or projects.
- Tile grid — `ECardGrid(.tile)` places the title below the icon for apps or assets.
- Adaptive layout — The theme supplies spacing and insets. Narrow panels use one column.

## Parameters, state and constraints
`ECardGridLayout` controls the arrangement of each `ECardItem`. Use a static `ECard` for controls that must remain visible. The host provides scrolling and stable item IDs. The example marks the selection with `.eActionSelected` and displays its name below the grids.

## Validation status and known limits
Resize the window to check the column count in both grids. Selecting an item should clear the previous selection. The example only updates local state. It never connects to a device or launches an app.
