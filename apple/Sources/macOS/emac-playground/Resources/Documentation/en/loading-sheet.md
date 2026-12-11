# ELoadingSheet

ID: designkit.mac.loading-sheet
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Show progress for work that needs exclusive access to the current window.

## Capabilities
- Window modality — `.eLoadingSheet` presents a native sheet above the owning window and keeps other windows available.
- Progress and cancellation — supply a validated `EProgressFraction` for measurable work. Omit it to show indeterminate progress. An optional cancel action supports the Escape key.

## Parameters, state and constraints
Set the presentation binding when work starts and clear it after completion, failure or cancellation. The cancel action requests cancellation. The example runs a five-second timer and supports early cancellation.
