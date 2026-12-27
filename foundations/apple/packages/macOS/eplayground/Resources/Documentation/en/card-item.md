# ECardItem

ID: designkit.mac.card-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.0.0

## Purpose
Give a device or project card a primary action and independent secondary controls.

## Capabilities
- Content — Provide a title and an `EIcon` or image, with an optional line of detail.
- Independent actions — Buttons in `actions` appear on hover, on keyboard focus or when VoiceOver is enabled.
- Layout — Standalone items use the summary layout. Inside `ECardGrid(.tile)`, they use the tile layout.

## Parameters, state and constraints
`action` handles clicks on the card body. Both `detail` and `actions` are optional. Secondary buttons are siblings of the primary button. The host handles confirmation, navigation and data updates.

## Validation status and known limits
Clicking the card body should increment the action count. The side button should toggle the online state without changing the count. The example uses local state. Verify keyboard and VoiceOver interactions in a foreground window.
