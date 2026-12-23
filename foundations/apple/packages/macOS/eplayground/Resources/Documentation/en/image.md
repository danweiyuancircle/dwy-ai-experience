# EImage

ID: designkit.mac.image
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## Purpose
Display a system symbol or an image asset.

## Capabilities
- Typography — the theme supplies the symbol's point size and weight.
- Placement — a toolbar uses the theme's toolbar glyph size.

## Parameters, state and constraints
Use EImage(systemName:) for SF Symbols or EImage(_:bundle:) for assets. Give a meaningful standalone icon a localized accessibility label. Hide decorative icons from accessibility.
