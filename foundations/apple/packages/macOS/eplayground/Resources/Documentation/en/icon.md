# EIcon

ID: designkit.mac.icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.2

## Purpose
Display a Lucide SVG icon.

## Capabilities
- Typography — the theme supplies the symbol's point size and weight.
- Placement — a toolbar uses the theme's toolbar glyph size.

## Parameters, state and constraints
Use EIcon("star") for Lucide icons, EImage(_:bundle:) for assets, and Image(lucide: "star") for native Image parameters. Give a meaningful standalone icon a localized accessibility label. Hide decorative icons from accessibility.
