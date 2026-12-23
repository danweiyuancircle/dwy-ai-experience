# ECopyButton

ID: designkit.mac.copy-action
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0
API available since: AppleAppKit 0.18.0

## Purpose
Copy a value to the system pasteboard with in-place confirmation.

## Capabilities
- Confirmation — the icon switches to a checkmark and resets by itself; VoiceOver announces the confirmation text.
- Pasteboard — previous pasteboard types are cleared so paste targets never read stale rich content.

## Parameters, state and constraints
Pass the value, a localized action name and a localized confirmation. Use onFailure to report a failed write. Check the result of EPasteboard.copy when the page shows its own toast.
