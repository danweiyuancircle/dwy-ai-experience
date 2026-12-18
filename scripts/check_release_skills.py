"""dwy-shared 的基础库发行单元及平台映射。"""
import re
import sys
from pathlib import Path, PurePosixPath

sys.path.insert(0, str(Path(__file__).resolve().parents[1] /
                       "dwy-cli/templates/ai-tools/skills/发布发版/dwy-library-release/scripts"))
from release import git, main, read  # noqa: E402

SKILLS = "dwy-cli/templates/ai-tools/skills/"
PACKAGES = {
    "": ("apple", "Apple/dwy-apple-appkit"),
    "@dwydev/eui@": ("frontend/eui", "Vue/dwy-vue-appkit"),
    "@dwydev/eui-react@": ("frontend/eui-react", "React/dwy-react-appkit"),
    "dwyeapi@": ("backend", "Python/dwy-python-appkit"),
    "dwy-webhooks@": ("backend/packages/ewebhooks", "Python/dwy-python-appkit"),
}


def manifest(root):
    if root == "apple":
        return "apple/CHANGELOG.md"
    if root.startswith("frontend/"):
        return root + "/package.json"
    if root.startswith("flutter/"):
        return root + "/pubspec.yaml"
    return root + "/pyproject.toml"


def packages(ref):
    result = PACKAGES.copy()
    for path in git("ls-tree", "-r", "--name-only", ref, "flutter/packages").splitlines():
        if re.fullmatch("flutter/packages/[^/]+/pubspec.yaml", path):
            name = re.search(r"^name:\s*(\w+)", read(ref, path), re.M)
            if not name:
                raise ValueError(f"{path} 缺少 name")
            result[name[1] + "@"] = (str(PurePosixPath(path).parent), "Flutter/dwy-flutter-appkit")
    specs = {
        prefix: {"manifest": manifest(root), "changelog": root + "/CHANGELOG.md",
                 "skills": [SKILLS + kit], "untagged": root.startswith("flutter/")}
        for prefix, (root, kit) in result.items()
    }
    ios = SKILLS + "Apple/dwy-ios"
    mac = SKILLS + "Apple/dwy-macos"
    specs[""]["platforms"] = {
        ("apple/Sources/iOS/", "apple/Templates/ios-app/"): [ios],
        ("apple/Sources/macOS/", "apple/Templates/macos-app/"): [mac],
        ("Package.swift", "apple/Sources/Shared/", "apple/Templates/common/"): [ios, mac, SKILLS + "Apple/dwy-swift"],
    }
    return "develop", specs


if __name__ == "__main__":
    main(packages)
