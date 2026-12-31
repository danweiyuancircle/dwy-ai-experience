# EShareButton

ID: designkit.mac.share-link
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0
API available since: AppleAppKit 0.18.0

## Purpose
Open the system share menu for a link, file or generated content.

## Capabilities
- System services — ShareLink provides AirDrop, Mail and installed share extensions; nothing is hard-coded.
- Lazy content — ESharedFile generates the file only after the user picks a target; a failure cancels the share.

## Parameters, state and constraints
Pass a localized title and a URL or ESharedFile. Use EMacKit EFileActions for a separate Save As entry.
