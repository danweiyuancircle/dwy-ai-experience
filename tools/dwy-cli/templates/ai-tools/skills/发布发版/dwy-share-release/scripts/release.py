"""基础库的版本与 Skill 同步检查。使用 Python 3.11+，只读取提交对象。"""
import json
import re
import shlex
import subprocess
import sys
import tomllib
from functools import cache
from pathlib import Path, PurePosixPath

CONFIG = "release-skills.json"
VERSION = r"\d+\.\d+\.\d+(?:-[A-Za-z0-9.-]+)?"


def git(*args):
    return subprocess.check_output(["git", "-c", "core.quotePath=false", *args], text=True).strip()


def read(ref, path):
    return git("show", f"{ref}:{path}")


def sections(content):
    return re.findall(rf"^## ({VERSION})(?=\s|$)[^\n]*\n(.*?)(?=^## |\Z)", content + "\n", re.M | re.S)


def version(ref, path):
    content = read(ref, path)
    if path.endswith(".md"):
        entries = sections(content)
        if not entries:
            raise ValueError("Changelog 缺少版本")
        return entries[0][0]
    if path.endswith(".json"):
        return json.loads(content)["version"]
    if path.endswith(".yaml"):
        match = re.search(r"^version:\s*(\S+)", content, re.M)
        if not match:
            raise ValueError(f"{path} 缺少 version")
        return match[1]
    return tomllib.loads(content)["project"]["version"]


def previous(prefix, tag, ref):
    # 按提交距离找上一版，Git 的版本排序可能把 beta 排在正式版前面。
    item = git("describe", "--tags", "--abbrev=0", "--always", "--match", prefix + "[0-9]*",
               "--exclude", tag, ref)
    if re.fullmatch(r"[0-9a-f]+", item):
        return None
    if not re.fullmatch(re.escape(prefix) + VERSION, item):
        raise ValueError(f"无法判断上一发布标签：{item}")
    return item


@cache
def config(ref):
    if not git("ls-tree", ref, "--", CONFIG):
        raise ValueError(f"未接入基础库检查，提交中缺少 {CONFIG}")
    data = json.loads(read(ref, CONFIG))
    packages = data["packages"]
    if not data["branch"] or not packages:
        raise ValueError(f"{CONFIG} 需要 branch 和 packages")
    for prefix, spec in packages.items():
        skills = spec["skills"]
        if not isinstance(skills, list) or not skills or not re.fullmatch(r"[\w@./-]*", prefix) or prefix.startswith("-"):
            raise ValueError(f"{CONFIG} 的标签前缀或 skills 无效")
        for path in [spec["changelog"], spec.get("manifest", spec["changelog"]), *skills]:
            if not path or str(PurePosixPath(path)) != path or path.startswith(("/", ":")) or ".." in path.split("/"):
                raise ValueError(f"需要仓库内的相对路径：{path}")
    return data["branch"], packages


def check(tag, ref, packages, branch_base=None, *, direct=True):
    for prefix in sorted(packages, key=len, reverse=True):
        if tag.startswith(prefix) and re.fullmatch(VERSION, tag[len(prefix):]):
            break
    else:
        if direct or any(p and tag.startswith(p) for p in packages):
            raise ValueError(f"未配置的基础库或错误的版本：{tag}")
        return
    number = tag[len(prefix):]
    spec = packages[prefix]
    log = spec["changelog"]
    path = spec.get("manifest", log)
    if git("rev-parse", "--is-shallow-repository") == "true":
        raise ValueError("需要完整 Git 历史和标签")
    entries = sections(read(ref, log))
    if version(ref, path) != number or not entries or entries[0][0] != number:
        raise ValueError(f"{tag} 与 {path} 或 {log} 最新版本不一致")
    base = previous(prefix, tag, ref)
    if not base and spec.get("untagged"):
        base = branch_base
    changed = (git("diff", "--no-renames", "--name-only", base, ref, "--") if base
               else git("ls-tree", "-r", "--name-only", ref)).splitlines()
    required = set(spec["skills"])
    if "platforms" in spec:
        for paths, skills in spec["platforms"].items():
            if any(item.startswith(paths) for item in changed):
                required.update(skills)
    print(f"{tag} 对照 {base or '首次发布'}，检查 {', '.join(sorted(required))}")
    if base:
        print(f"核对公开接口、行为和迁移说明：git diff {base} {ref}")
    records = [line for line in entries[0][1].splitlines() if "Skill 同步检查：" in line]
    missing = []
    for skill in sorted(required):
        directory = skill + "/"
        name = PurePosixPath(skill).name
        if not git("ls-tree", ref, "--", directory + "SKILL.md"):
            missing.append(name + "（缺少 SKILL.md）")
            continue
        updated = [path for path in changed if path.startswith(directory) and path.endswith(".md")
                   and git("ls-tree", ref, "--", path)]
        if any("已更新" in line and any(path in re.split(r"[\s`，、。]+", line) for path in updated)
               for line in records):
            continue
        if any(re.search(rf"Skill 同步检查：\s*{re.escape(name)}\s+无需更新[，。]\s*\w{{4,}}", line) for line in records):
            continue
        missing.append(name)
    if missing:
        raise ValueError(f"{log} 缺少有效 Skill 同步检查：{', '.join(missing)}。记录实际更新路径或逐项说明无需更新的依据。")


def legacy_manifest(path, ref):
    """目录重组时识别原位置，避免把未升版的包迁移误判为发版。"""
    roots = (
        ("foundations/apple", "apple"),
        ("foundations/flutter", "flutter"),
        ("foundations/web", "frontend"),
        ("foundations/backend-py", "foundations/backend"),
        ("foundations/backend-py", "backend"),
        ("foundations/backend", "backend"),
        ("tools/dwy-cli", "dwy-cli"),
    )
    for current, legacy in roots:
        if not path.startswith(current + "/"):
            continue
        candidate = legacy + path[len(current):]
        if git("ls-tree", ref, "--", candidate):
            return candidate
    return None


def pre_push(resolve, config_ref):
    for line in sys.stdin:
        _, head, dest, old = line.split()
        if not head.strip("0"):
            continue
        # 旧分支可能早于检查配置。仅主干和对应发行标签要求目标提交包含配置。
        if resolve is config and not git("ls-tree", head, "--", CONFIG):
            branch, packages = config(config_ref)
            if dest.startswith("refs/tags/"):
                tag = dest.removeprefix("refs/tags/")
                if not any(re.fullmatch(re.escape(prefix) + VERSION, tag) for prefix in packages):
                    continue
            elif dest != f"refs/heads/{branch}":
                continue
            raise ValueError(f"发布提交中缺少 {CONFIG}")
        branch, packages = resolve(head)
        if dest.startswith("refs/tags/"):
            check(dest.removeprefix("refs/tags/"), head, packages, direct=False)
        elif dest == f"refs/heads/{branch}" and old.strip("0"):
            paths = git("diff", "--name-only", old, head, "--").splitlines()
            for prefix, spec in packages.items():
                path = spec.get("manifest", spec["changelog"])
                if path in paths:
                    previous_path = legacy_manifest(path, old)
                    if previous_path and version(head, path) == version(old, previous_path):
                        continue
                    current = version(head, path)
                    if not git("ls-tree", old, "--", path) or current != version(old, path):
                        check(prefix + current, head, packages, old)


def install():
    branch, _ = config("HEAD")
    config_ref = f"refs/heads/{branch}"
    config(config_ref)
    hook = Path(git("rev-parse", "--git-path", "hooks/pre-push")).resolve()
    expected = Path(git("rev-parse", "--git-common-dir")).resolve() / "hooks/pre-push"
    if hook != expected or hook.parent.is_symlink():
        raise ValueError("自定义或共享 hooks 目录，需要按已有流程接入 --pre-push")
    command = f"#!/bin/sh\nexec python3 {shlex.quote(str(Path(__file__).absolute()))} --pre-push {shlex.quote(config_ref)}\n"
    hook.parent.mkdir(exist_ok=True)
    if not hook.exists():
        with hook.open("x") as output:
            output.write(command)
    elif hook.read_text() != command:
        raise ValueError("已有 pre-push，保留原文件并串联检查")
    hook.chmod(0o755)


def main(resolve=config):
    """使用仓库的版本映射执行预检，默认从提交中的 release-skills.json 加载。"""
    try:
        if sys.argv[1:2] == ["--pre-push"] and len(sys.argv) <= 3:
            pre_push(resolve, sys.argv[2] if len(sys.argv) == 3 else "HEAD")
        elif sys.argv[1:] == ["--install"] and resolve is config:
            install()
        elif len(sys.argv) == 2:
            check(sys.argv[1], "HEAD", resolve("HEAD")[1])
        else:
            raise ValueError("需要拟发标签或 --pre-push")
    except (OSError, TypeError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f"发版检查失败：{error}")


if __name__ == "__main__":
    main()
