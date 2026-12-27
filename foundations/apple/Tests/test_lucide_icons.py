"""检查 Apple 源码和 Playground 的功能图标入口与静态资源名。"""
import re
import unittest
from pathlib import Path


PACKAGES = Path(__file__).resolve().parents[1] / "packages"
CATALOG = PACKAGES / "Icons/Lucide.xcassets"
AUTH_VIEW = Path("iOS/ekit/UI/Auth/EAuthFlowView.swift")
APPLE_SIGN_IN = 'Label(copy("appleSignIn"), systemImage: "apple.logo")'
MAC_IMAGE = Path("macOS/ekit/UI/Design/EButtons.swift")
APPLE_SIGN_IN_LOGO = 'public static var appleSignInLogo: Image { Image(systemName: "apple.logo") }'
UPSTREAM = {("iOS", "PermissionsKit"), ("macOS", "PermissionFlow")}
NATIVE = {
    "Image", "UIImage", "NSImage", "Label", "Button", "Menu", "Toggle",
    "Picker", "Tab", "NavigationLink", "ContentUnavailableView", "ShareLink",
    "ControlGroup", "DisclosureGroup", "GroupBox", "MenuBarExtra",
}
TOKEN = re.compile(
    r'//[^\n]*|/\*.*?\*/|""".*?"""|"(?:\\.|[^"\\])*"'
    r'|(?P<arg>\b(?:systemName|systemSymbolName|systemImage|fallbackSymbol|lucide))'
    r'\s*:\s*(?:"(?P<literal>[^"\\]*)")?'
    r'|(?P<icon>\bEIcon\s*\(\s*"(?P<icon_name>[^"\\]*)"\s*\))'
    r'|(?P<open>(?:(?P<call>\w+)(?:\.init)?\s*)?\()|\)', re.S
)


def violations(path, source, names):
    if path == AUTH_VIEW:
        source = source.replace(APPLE_SIGN_IN, "")
    if path == MAC_IMAGE:
        source = source.replace(APPLE_SIGN_IN_LOGO, "")
    # 跟踪嵌套调用，区分原生 Label 和仍接受 systemImage 参数的 E 组件。
    calls = []
    for token in TOKEN.finditer(source):
        if token["icon"]:
            name = token["icon_name"]
            if name not in names:
                line = source.count("\n", 0, token.start()) + 1
                yield f"{path}:{line} Lucide 资源未收录 {name!r}"
        elif token.group("arg"):
            arg, name = token.group("arg", "literal")
            if arg != "lucide" and calls and calls[-1] in NATIVE:
                reason = f"{calls[-1]} 使用了系统符号入口 {arg}"
            elif name is not None and name not in names:
                reason = f"Lucide 资源未收录 {name!r}"
            else:
                continue
            line = source.count("\n", 0, token.start()) + 1
            yield f"{path}:{line} {reason}"
        elif token["open"]:
            calls.append(token["call"])
        elif token[0] == ")" and calls:
            calls.pop()


class LucideIconTests(unittest.TestCase):
    def test_functional_icons(self):
        names = set()
        for group in CATALOG.glob("lucide-*.imageset"):
            name = group.stem[len("lucide-"):]
            self.assertRegex(name, r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
            self.assertTrue((group / f"{name}.svg").is_file(), group)
            names.add(name)
        self.assertTrue(names, f"缺少 Lucide 图标目录 {CATALOG}")
        errors = []
        for file in sorted(PACKAGES.rglob("*.swift")):
            path = file.relative_to(PACKAGES)
            if path.parts[:2] in UPSTREAM or ".build" in path.parts:
                continue
            errors.extend(violations(path, file.read_text(encoding="utf-8"), names))
        if errors:
            self.fail("\n" + "\n".join(errors))

    def test_icon_boundaries(self):
        def errors(source, path=Path("Example.swift")):
            return list(violations(path, source, {"plus"}))

        for source in (
            'Image(systemName: name)', 'NSImage(systemSymbolName: icon, accessibilityDescription: nil)',
            'UIImage.init(systemName: "plus")', 'Label(copy("title"),\n systemImage: name)',
            'Button("Add", systemImage: "plus") {}', 'EIcon(systemName: "xmark.circle")',
            'Image(lucide: "missing")', 'EIcon("missing")', APPLE_SIGN_IN,
        ):
            self.assertTrue(errors(source), source)
        self.assertFalse(errors(APPLE_SIGN_IN, AUTH_VIEW))
        self.assertFalse(errors(APPLE_SIGN_IN_LOGO, MAC_IMAGE))
        self.assertTrue(errors(APPLE_SIGN_IN_LOGO))
        self.assertTrue(errors('Image(systemName: "apple.logo")', MAC_IMAGE))
        self.assertFalse(errors('EButton("Add", systemImage: "plus") {} // Image(systemName: name)'))
        self.assertFalse(errors('Label("Add", lucide: "plus")'))
