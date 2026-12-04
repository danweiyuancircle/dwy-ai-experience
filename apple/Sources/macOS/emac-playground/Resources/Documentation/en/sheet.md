# ESheet

ID: designkit.mac.sheet
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Present a short task or custom settings in the current window’s native sheet.

## Capabilities
- Native presentation — eSheet accepts a Boolean or item binding and fits the presentation to its content.
- Shared layout — ESheet keeps the title and footer outside the scrollable body.
- Standard business settings — eBusinessSettingsSheet uses the same presentation and title bar. The preview uses EBusinessStandardSettings, including Help and Feedback and About.

## Parameters, state and constraints
Keep edits in a draft when Cancel needs to discard them. Set an appropriate frame for a scrollable sheet, as the example does. Use the system keyboard shortcuts for the footer's Cancel and Save actions. Use EAlert for short confirmations and EToolWindow for tools that can remain open while work continues.

## Validation status and known limits
The preview uses local state. Foreground keyboard, cancel and settings selection should be checked in a native window.
