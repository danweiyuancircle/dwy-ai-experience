# ELoading

ID: designkit.mac.loading
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Show progress in the region that owns the task.

## Capabilities
- Inline — ELoading() shows a spinner with an optional localized Text title.
- Local — .eLoading blocks only its host and offers optional cancellation. Reduce Transparency uses a solid surface.
- Window — .eLoading(isLoading, title: title, scope: .window) attaches to the current window and supports Escape to cancel. Play or pause the measured progress demo.

## Parameters, state and constraints
The host clears loading after completion or cancellation cleanup. A cancellation request does not imply completion.
