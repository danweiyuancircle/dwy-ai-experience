# EProActionButton

ID: designkit.mac.pro-action-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## Purpose
Compare locked and unlocked actions using EProActionButton and eProLock.

## Capabilities
- Placement — Place a lock on the corner of an icon or tile, at the end of a row, or beside an inline or primary label.
- Actions — A locked action remains clickable. Busy and disabled controls ignore further clicks.
- Menu — EAction uses its single icon slot for the lock when lockedHint is present.

## Parameters, state and constraints
Supply the current entitlement and a localized hint. The host checks access before carrying out an action.

## Validation status and known limits
Both samples count clicks locally and follow the preview appearance. Neither initiates a purchase.
