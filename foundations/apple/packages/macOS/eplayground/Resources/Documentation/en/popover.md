# EPopover

ID: designkit.mac.popover
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 3.1.0

## Purpose
Show a short selection or contextual content in a native popover anchored to its trigger.

## Capabilities
- Icon trigger — use a localized title and Lucide SVG to create a themed icon button.
- Custom trigger — pass the supplied `show` action to a button. Supply an `isPresented` binding when the caller also controls presentation.
- Closing — call the content's `dismiss` action after a selection. The system handles outside dismissal.

## Parameters, state and constraints
- The popover attaches to the trigger's bounds by default. Omit `arrowEdge` to let SwiftUI choose its direction.
- Size and pad the content for the task. The example uses `EChoicePicker` with `.radioGroup` to display native radio buttons.
