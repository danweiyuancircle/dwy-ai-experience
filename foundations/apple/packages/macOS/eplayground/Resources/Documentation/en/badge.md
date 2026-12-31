# EBadge

ID: designkit.mac.badge
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Add an unread count or a dot to a host view.

## Capabilities
- Warning — warningFill provides an orange background. Digits use black or white based on contrast.
- Count — non-positive counts hide the badge. The default cap is 99+ and max can lower it to 9+.
- Layout — counts float at the top trailing corner in both window toolbars and content views.
- Accessibility — VoiceOver receives the full count. Describe the meaning of a dot on the host.

## Parameters, state and constraints
Wrap the custom button label in EBadge outside the fixed-size iconOnly slot. Leave room between adjacent icons for the widest count.

## Validation status and known limits
The catalog checks the example source against the fixture. Verify layout and VoiceOver in a running macOS app.
