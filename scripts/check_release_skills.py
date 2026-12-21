"""dwy-shared 的基础库发行单元及平台映射。"""
import re
import sys
from pathlib import Path, PurePosixPath

sys.path.insert(0, str(Path(__file__).resolve().parents[1] /
                       "tools/dwy-cli/templates/ai-tools/skills/发布发版/dwy-share-release/scripts"))
from release import git, main, read  # noqa: E402

SKILLS = "tools/dwy-cli/templates/ai-tools/skills/"
PACKAGES = {
    "": ("foundations/apple", "Apple/dwy-apple-appkit"),
    "@dwydev/eui@": ("foundations/web/eui", "Vue/dwy-vue-appkit"),
    "@dwydev/eui-react@": ("foundations/web/eui-react", "React/dwy-react-appkit"),
    "dwyeapi@": ("foundations/backend-py", "Python/dwy-python-appkit"),
    "dwy-webhooks@": ("foundations/backend-py/packages/ewebhooks", "Python/dwy-python-appkit"),
    "foundations/backend-go/v": ("foundations/backend-go", "Go/dwy-go-appkit"),
}


def manifest(root):
    if root in ("foundations/apple", "foundations/backend-go"):
        return root + "/CHANGELOG.md"
    if root.startswith("foundations/web/"):
        return root + "/package.json"
    if root.startswith("foundations/flutter/"):
        return root + "/pubspec.yaml"
    return root + "/pyproject.toml"


def packages(ref):
    result = PACKAGES.copy()
    for path in git("ls-tree", "-r", "--name-only", ref, "foundations/flutter/packages").splitlines():
        if re.fullmatch("foundations/flutter/packages/[^/]+/pubspec.yaml", path):
            name = re.search(r"^name:\s*(\w+)", read(ref, path), re.M)
            if not name:
                raise ValueError(f"{path} 缺少 name")
            result[name[1] + "@"] = (str(PurePosixPath(path).parent), "Flutter/dwy-flutter-appkit")
    specs = {
        prefix: {"manifest": manifest(root), "changelog": root + "/CHANGELOG.md",
                 "skills": [SKILLS + kit], "untagged": root.startswith("foundations/flutter/")}
        for prefix, (root, kit) in result.items()
    }
    ios = SKILLS + "Apple/dwy-ios"
    mac = SKILLS + "Apple/dwy-macos"
    specs[""]["platforms"] = {
        ("foundations/apple/Sources/iOS/", "foundations/apple/Templates/ios-app/"): [ios],
        ("foundations/apple/Sources/macOS/", "foundations/apple/Templates/macos-app/"): [mac],
        ("Package.swift", "foundations/apple/Sources/Shared/", "foundations/apple/Templates/common/"): [ios, mac, SKILLS + "Apple/dwy-swift"],
    }
    return "develop", specs


if __name__ == "__main__":
    main(packages)
