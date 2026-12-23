# EBusinessSettingsPanel

ID: designkit.mac.settings-panel
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Show the standard settings window: a left sidebar and one scrolling page.

## Capabilities
- Sidebar — system sidebar list, one section visible at a time.
- Pages — General, Shortcuts, Unlock, Help and Feedback, and About. Debug builds also include Developer Options.
- Help and Feedback — share the current app’s logs and system information or use sample contacts to draft an email, open a link or copy contact details.
- Close — a sheet supplies one close action for the button and Escape.

## Parameters, state and constraints
The preview keeps language, appearance and text size in memory. The main window saves app preferences. Shortcuts share storage with the shortcut demo. Restore, help, privacy and rating actions only show a preview.
