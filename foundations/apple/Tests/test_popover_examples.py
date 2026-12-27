"""Guard the copyable popover examples on both platforms."""
import unittest
from pathlib import Path


class PopoverExampleTests(unittest.TestCase):
    def test_selection_dismisses_but_read_only_details_need_no_action(self):
        for platform in ("macOS", "iOS"):
            with self.subTest(platform=platform):
                path = Path(__file__).resolve().parents[1] / "packages" / platform
                source = (path / "eplayground/Fixtures/PopoverExample.swift").read_text()
                selection, details = source.split('} content: {', 1)
                self.assertIn("dismiss()", selection)
                self.assertIn("Current quality", details)
                self.assertNotRegex(details, r"\b(?:E?Button|dismiss)\b")
