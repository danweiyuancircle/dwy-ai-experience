# EMenu

ID: designkit.mac.menu
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## Purpose
Present actions, grouped items and native toggle semantics.

Content menus with text use the same minimum height and corner radius as content buttons.

## Capabilities
- Nested commands — Open Mixed menu, More actions, then Appearance. The system opens and closes submenus.
- Native menu — items, state marks and keyboard behavior are rendered by the system.
- Custom trigger — a ViewBuilder label supports icons or images; icon-only triggers need an accessibility label.
- Localized title — a LocalizedStringResource title builds a text trigger.
- Split menu — primaryAction runs from the main region; the menu indicator opens alternatives.

## Parameters, state and constraints
Opening or cancelling a menu must not execute actions. Do not nest a Button inside the trigger label or use this as a replacement for Picker.

Icons are optional and owned by the caller: use a native Button with a Label and Lucide SVG for an icon, or Text for a text-only item. EMenu applies titleAndIcon to the native Menu as its default label strategy so supplied Label icons, including grouped and submenu items, remain visible on macOS 27; it does not invent icons for Text. Trigger labels follow the caller's Label or Text and can use a more local labelStyle override, such as iconOnly. Trigger and item labels remain independent: a text trigger can open icon items, and an icon-and-text trigger can open text items. Native selection marks, Toggle state, submenu arrows, disabled items and destructive roles stay with the system.

In the content area, the systemImage initializer gives ordinary and split icon menus a neutral native appearance and equal trigger widths at the same control size. The preview puts both beside each other. Its other menus show a text trigger, icon items, grouped content, Toggle, a submenu, disabled and destructive actions. Actions update the visible local count or Boolean Binding.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.
