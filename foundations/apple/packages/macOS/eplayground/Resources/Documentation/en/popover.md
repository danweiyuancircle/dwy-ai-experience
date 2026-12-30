# EPopover

ID: designkit.mac.popover
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.1.3

## Purpose
Show a short selection or contextual content in a native popover anchored to its trigger.

## Capabilities
- Icon trigger — use a localized title and Lucide SVG to create a themed icon button.
- Custom trigger — pass the supplied `show` action to a button. Supply an `isPresented` binding when the caller also controls presentation.
- Closing — read-only content dismisses on outside click without a Close button. Call `dismiss()` after a single choice. Keep multiple selections and sliders open while editing.

## Parameters, state and constraints
- The popover attaches to the trigger's bounds by default. Omit `arrowEdge` to let SwiftUI choose its direction.
- Size and pad the content for the task. The ESegmented example closes the popover after the selection changes.
