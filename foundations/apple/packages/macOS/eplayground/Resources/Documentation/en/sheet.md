# ESheet

ID: designkit.mac.sheet
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.3.0

## Purpose
Present a short task or custom settings in the current window’s native sheet.

## Capabilities
- Header — Type a name to enable Copy. Copy and Close share the same compact hit area (32 pt by default) and hover or keyboard focus feedback. Place actions directly in the toolbar slot and let the header set their style.
- In AppleAppKit 0.35.0 or later, pass a running or failed task to replace the body and actions. Clear it to show the result.
- Native presentation — eSheet accepts a Boolean or item binding and fits the presentation to its content.
- Shared layout — ESheet keeps the title and footer outside the scrollable body.
- Close button — `onClose` adds `ESheetCloseButton` to the title bar. The button has a localized accessible name and responds to Escape.
- Standard business settings — eBusinessSettingsSheet uses the same presentation and title bar. The preview uses EBusinessStandardSettings, including Help and Feedback and About.

## Parameters, state and constraints
Keep edits in a draft when Cancel needs to discard them. Set an appropriate frame for a scrollable sheet, as the example does. Choose Show sheet to see the close button in the title bar. The close button, Escape, and Cancel discard the draft. Return saves a nonempty change after trimming surrounding whitespace. A custom title bar can use `ESheetCloseButton` directly. Use EAlert for short confirmations and EToolWindow for tools that can remain open while work continues.

## Validation status and known limits
Draft edits stay in the preview. Selecting a feedback channel can open a mail draft or a link, or copy the displayed contact. Foreground keyboard, cancel and settings selection should be checked in a native window.
