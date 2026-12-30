# EManagementPage

ID: designkit.mac.management-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## Purpose
Browse devices, applications or templates with a shared header and search controls.

## Capabilities
- Tools — the optional tools slot accepts an ESearchField first, then filters, menus and buttons. Search takes the remaining width. Other controls use their ideal sizes and wrap as needed. Omit search for an actions-only row.
- Content — use ECardGrid(.summary) for devices, ECardGrid(.tile) for apps or ESettingsGroup for always-visible switches.
- Actions — supply creation actions in the page header and secondary actions on each ECardItem.

## Parameters, state and constraints
Use ManagementPageExample(scene: .apps) for apps, .devices for devices, .materials for assets or .templates for file templates. The host owns search, selection and item IDs. Do not add an outer scroll view. Empty results use inline EStateView so filters stay available. Actions only affect the example.
