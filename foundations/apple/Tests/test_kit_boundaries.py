"""约束单个 Kit 内 SwiftPM 无法检查的源码分层。"""
import re
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[1] / "packages"


class KitBoundaries(unittest.TestCase):
    def test_control_corners_follow_platform_theme(self):
        """只检查基础控件目录的直接圆角字面量，排除业务布局和示例。"""
        literal = re.compile(r"\bcornerRadius\s*[:(]\s*\d")
        violations = []
        for platform in ("macOS", "iOS"):
            for path in (SOURCES / platform / "ekit").glob("**/Design/*.swift"):
                if path.name == "EControlTheme.swift":
                    continue
                for number, line in enumerate(path.read_text().splitlines(), 1):
                    code = line.partition("//")[0]
                    if literal.search(code):
                        violations.append(f"{path.relative_to(SOURCES)}:{number}")
        self.assertFalse(violations, f"Use the field, card or tag radius from EControlTheme: {violations}")

    def test_google_sign_in_uses_platform_core(self):
        self.assertFalse((SOURCES / "Integrations").exists())
        for platform in ("iOS", "macOS"):
            self.assertTrue((SOURCES / platform / "ekit/Core/EGoogleSignInProvider.swift").is_file(), platform)

    def test_dropdown_and_settings_contract(self):
        obsolete = re.compile(r"\b(?:EMenu|EMenuItem|EPicker|EPickerPresentation|EBusinessSettingsGroup|EThemePickerView|ELanguagePickerView)\b|\bESettingsRow\s*\(")
        for platform in ("macOS", "iOS"):
            for folder in ("ekit", "eplayground"):
                for path in (SOURCES / platform / folder).rglob("*.swift"):
                    source = path.read_text()
                    if path.name not in {"ESelectionControls.swift", "EControls.swift"}:
                        self.assertNotRegex(source, r"\bPicker\s*\(", str(path))
                    if "Fixtures" in path.parts:
                        self.assertNotRegex(source, r"\bMenu\s*[\({]", str(path))
                    match = obsolete.search(source)
                    if match:
                        self.fail(f"{path.relative_to(SOURCES)} uses obsolete {match.group()}")

    def test_platform_imports(self):
        for folder, forbidden in (
            ("Shared", "SwiftUI|UIKit|AppKit|EIosKit|EMacKit"),
            ("iOS/ekit", "AppKit|EMacKit"),
            ("macOS/ekit", "UIKit|EIosKit"),
        ):
            files = list((SOURCES / folder).rglob("*.swift"))
            self.assertTrue(files, folder)
            for file in files:
                if file.is_relative_to(SOURCES / "Shared/eplayground/Hosts"):
                    continue  # 双端示例是独立 App，按平台导入 UI。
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

    def test_apple_views_use_theme_colors(self):
        """检查直接指定的 SwiftUI 颜色。动态解析和原生材质另由渲染测试覆盖。"""
        names = (r"primary|secondary|tertiary|quaternary|accentColor|black|white|gray|red|orange|"
                 r"yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown")
        direct = re.compile(
            rf"\bColor(?:\(|\.(?:{names})\b)|"
            rf"\.(?:foregroundStyle|foregroundColor|background|tint|fill|stroke|strokeBorder|shadow)"
            rf"\(\s*(?:color:\s*)?\.(?:{names})\b"
        )
        # 系统焦点、渠道标识、预览选色与设备插画有独立的色彩来源。
        exceptions = {
            "EFields.swift": ("Color(nsColor: .keyboardFocusIndicatorColor)",),
            "EFeedbackContact.swift": ('Image("FeedbackDiscord"',),
            "EPreviewArea.swift": ("theme.accent = Color(nsColor:",),
            "EWorkspacePreview.swift": ("Circle().fill(.white", "Circle().fill(.black", "bezel.strokeBorder(.black"),
        }
        violations = []
        for platform in ("macOS", "iOS"):
            for module in ("ekit", "eplayground"):
                for file in (SOURCES / platform / module).rglob("*.swift"):
                    if file.name == "EControlTheme.swift":
                        continue
                    for number, line in enumerate(file.read_text().splitlines(), 1):
                        if line.lstrip().startswith("//") or not direct.search(line):
                            continue
                        if any(marker in line for marker in exceptions.get(file.name, ())):
                            continue
                        violations.append(f"{file.relative_to(SOURCES)}:{number} {line.strip()}")
        self.assertEqual(violations, [], "\n".join(violations))
