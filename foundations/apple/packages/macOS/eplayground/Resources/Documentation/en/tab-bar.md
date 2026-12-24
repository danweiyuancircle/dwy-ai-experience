# ETabBar

ID: designkit.mac.tab-bar
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## Purpose
Add, switch and close workspace pages in a single window.

## Capabilities
- Editing — onAdd returns an item or nil to cancel. Existing IDs are selected once.
- Pinning — canClose protects individual tabs and pins a protected first tab.
- Navigation — use arrow keys, Delete or the all-tabs menu. Selection scrolls into view.

## Parameters, state and constraints
Bind an array and an optional selected ID. Use stable unique IDs. Closing the selected page prefers its right neighbor, then its left, then nil. The host manages content and resources.
