"""校验拟发布提交中的基础库版本和 Skill 同步记录。需要 Python 3.11 和完整 Git 历史。"""
import json
import re
import subprocess
import sys
import tomllib
from functools import cache
from pathlib import PurePosixPath

SKILLS = "dwy-cli/templates/ai-tools/skills/"
VERSION = r"\d+\.\d+\.\d+(?:-[A-Za-z0-9.-]+)?"
PACKAGES = {
    "": ("apple", "Apple/dwy-apple-appkit"),
    "@dwydev/eui@": ("frontend/eui", "Vue/dwy-vue-appkit"),
    "@dwydev/eui-react@": ("frontend/eui-react", "React/dwy-react-appkit"),
    "dwyeapi@": ("backend", "Python/dwy-python-appkit"),
    "dwy-webhooks@": ("backend/packages/ewebhooks", "Python/dwy-python-appkit"),
}


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def read(ref, path):
    return git("show", f"{ref}:{path}")


def manifest(root):
    if root == "apple":
        return "apple/CHANGELOG.md"
    if root.startswith("frontend/"):
        return root + "/package.json"
    if root.startswith("flutter/"):
        return root + "/pubspec.yaml"
    return root + "/pyproject.toml"


def sections(content):
    return re.findall(rf"^## ({VERSION})(?=\s|$)[^\n]*\n(.*?)(?=^## |\Z)", content + "\n", re.M | re.S)


def version(ref, root):
    content = read(ref, manifest(root))
    if root == "apple":
        entries = sections(content)
        if not entries:
            raise ValueError("apple/CHANGELOG.md 缺少版本")
        return entries[0][0]
    if root.startswith("frontend/"):
        return json.loads(content)["version"]
    if root.startswith("flutter/"):
        match = re.search(r"^version:\s*(\S+)", content, re.M)
        if not match:
            raise ValueError(f"{root} 缺少 version")
        return match[1]
    return tomllib.loads(content)["project"]["version"]


@cache
def packages(ref):
    result = PACKAGES.copy()
    for path in git("ls-tree", "-r", "--name-only", ref, "flutter/packages").splitlines():
        if re.fullmatch("flutter/packages/[^/]+/pubspec.yaml", path):
            name = re.search(r"^name:\s*(\w+)", read(ref, path), re.M)
            if not name:
                raise ValueError(f"{path} 缺少 name")
            result[name[1] + "@"] = (str(PurePosixPath(path).parent), "Flutter/dwy-flutter-appkit")
    return result


def previous(prefix, tag, ref):
    # 按提交距离找上一版，Git 的版本排序可能把 beta 排在正式版前面。
    item = git("describe", "--tags", "--abbrev=0", "--always", "--match", prefix + "[0-9]*",
               "--exclude", tag, ref)
    if re.fullmatch(r"[0-9a-f]+", item):
        return None
    if not re.fullmatch(re.escape(prefix) + VERSION, item):
        raise ValueError(f"无法判断上一发布标签：{item}")
    return item


def check(tag, ref, branch_base=None):
    prefix, _, number = tag.rpartition("@")
    prefix = prefix + "@" if "@" in tag else ""
    root, kit = packages(ref)[prefix]
    log = root + "/CHANGELOG.md"
    if git("rev-parse", "--is-shallow-repository") == "true":
        raise ValueError("需要完整 Git 历史和标签")
    entries = sections(read(ref, log))
    if not re.fullmatch(VERSION, number) or version(ref, root) != number or not entries or entries[0][0] != number:
        raise ValueError(f"{tag} 与 {manifest(root)} 或 {log} 最新版本不一致")
    base = previous(prefix, tag, ref)
    if not base and root.startswith("flutter/"):
        base = branch_base
    changed = (git("diff", "--no-renames", "--name-only", base, ref, "--") if base
               else git("ls-tree", "-r", "--name-only", ref)).splitlines()
    required = {kit}
    if root == "apple":
        for path in changed:
            if path == "Package.swift" or path.startswith(("apple/Sources/Shared/", "apple/Templates/common/")):
                required.update(("Apple/dwy-swift", "Apple/dwy-ios", "Apple/dwy-macos"))
            for platform in ("macOS", "iOS"):
                if path.startswith((f"apple/Sources/{platform}/", f"apple/Templates/{platform.lower()}-app/")):
                    required.add("Apple/dwy-" + platform.lower())
    print(f"{tag} 对照 {base or '首次发布'}，检查 {', '.join(sorted(required))}")
    if base:
        print(f"核对公开接口、行为和迁移说明：git diff {base} {ref} -- {root}" +
              (" Package.swift" if root == "apple" else ""))
    records = [line for line in entries[0][1].splitlines() if "Skill 同步检查：" in line]
    missing = []
    for skill in sorted(required):
        directory = SKILLS + skill + "/"
        name = skill.split("/")[1]
        if not git("ls-tree", ref, "--", directory + "SKILL.md"):
            missing.append(name + "（缺少 SKILL.md）")
            continue
        updated = [path for path in changed if path.startswith(directory) and path.endswith(".md")
                   and git("ls-tree", ref, "--", path)]
        if any("已更新" in line and any(path in re.split(r"[\s`，、。]+", line) for path in updated)
               for line in records):
            continue
        if any(re.search(rf"Skill 同步检查：\s*{name}\s+无需更新[，。]\s*\w{{4,}}", line) for line in records):
            continue
        missing.append(name)
    if missing:
        raise ValueError(f"{log} 缺少有效 Skill 同步检查：{', '.join(missing)}。记录实际更新路径或逐项说明无需更新的依据。")


def pre_push():
    for line in sys.stdin:
        _, head, dest, old = line.split()
        if not head.strip("0"):
            continue
        if dest.startswith("refs/tags/"):
            tag = dest.removeprefix("refs/tags/")
            if re.fullmatch(VERSION, tag) or any(p and tag.startswith(p) for p in packages(head)):
                check(tag, head)
        elif dest == "refs/heads/develop" and old.strip("0"):
            paths = git("diff", "--name-only", old, head, "--").splitlines()
            if not any(path.endswith(("/package.json", "/pubspec.yaml", "/pyproject.toml", "apple/CHANGELOG.md"))
                       for path in paths):
                continue
            for prefix, (root, _) in packages(head).items():
                path = manifest(root)
                if path in paths:
                    current = version(head, root)
                    if not git("ls-tree", old, "--", path) or current != version(old, root):
                        check(prefix + current, head, old)


if __name__ == "__main__":
    try:
        if sys.argv[1:] == ["--pre-push"]:
            pre_push()
        elif len(sys.argv) == 2:
            check(sys.argv[1], "HEAD")
        else:
            raise ValueError("用法：python3 scripts/check_release_skills.py <拟发标签> 或 --pre-push")
    except (ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f"发版检查失败：{error}")
