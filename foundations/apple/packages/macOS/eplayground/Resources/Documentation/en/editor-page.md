# EEditorPage

ID: designkit.mac.editor-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.2

## Purpose
Edit a draft with a page title, scrollable fields and persistent actions.

## Capabilities
- Fields — pass EField and EInput directly. EEditorPage provides EForm.
- Footer — place Cancel before the primary Save button. The page supplies EActionGroup.

## Parameters, state and constraints
Keep the draft separate from saved data. The example restores the last saved value on Cancel and disables Save for blank or unchanged names. Replace local assignment with the host's actual save operation.
