"""约束单个 Kit 内 SwiftPM 无法检查的源码分层。"""
import re
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[1] / "Sources"


class KitBoundaries(unittest.TestCase):
    def test_platform_imports(self):
        for folder, forbidden in (
            ("Shared", "SwiftUI|UIKit|AppKit|EIosKit|EMacKit"),
            ("iOS/ekit", "AppKit|EMacKit"),
            ("macOS/ekit", "UIKit|EIosKit"),
        ):
            files = list((SOURCES / folder).rglob("*.swift"))
            self.assertTrue(files, folder)
            for file in files:
                self.assertNotRegex(file.read_text(), rf"\bimport\s+({forbidden})\b", str(file))

    def test_core_does_not_reference_upper_layers(self):
        declaration = re.compile(
            r"^(?:public |final |package |open )*(?:class|struct|enum|protocol|typealias) (E\w+)", re.M
        )
        for folder in ("Shared/eshared-kit", "iOS/ekit", "macOS/ekit"):
            kit = SOURCES / folder
            files = {file: file.read_text() for file in kit.rglob("*.swift")}
            self.assertTrue(any(file.parent == kit / "Core" for file in files), folder)
            upper, views = set(), set()
            for file, text in files.items():
                layer = file.relative_to(kit).parts[0]
                if layer != "Core":
                    upper.update(declaration.findall(text))
                if layer in ("UI", "Design"):
                    views.update(declaration.findall(text))
            for file, text in files.items():
                layer = file.relative_to(kit).parts[0]
                if layer in ("UI", "Design"):
                    continue
                forbidden = upper if layer == "Core" else views
                code = re.sub(r"//.*", "", text)
                self.assertFalse(forbidden.intersection(re.findall(r"\bE\w+", code)), str(file))
