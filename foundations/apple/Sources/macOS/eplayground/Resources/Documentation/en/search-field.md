# ESearchField

ID: designkit.mac.search-field
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Filter devices or files inside a view. Type Mac, then clear the search.

## Capabilities
- Native search — NSSearchField owns the search icon, clear button, focus and keyboard behavior.
- Theme — The field inherits the host font size, control size and minimum search area height.
- Binding — The field updates the query. The host handles filtering and requests.

## Parameters, state and constraints
Prefer searchable for toolbars and sidebars. Use EInputView for plain or secure entry. The field does not save search history.
