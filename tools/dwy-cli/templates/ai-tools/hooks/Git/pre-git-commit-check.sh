#!/bin/bash
# PreToolUse 在命令执行前检查参数，原生 pre-commit 只能检查 Git 已准备好的索引。
exec python3 - "$0" 3<&0 <<'PY'
import datetime
import json
import os
import re
import shlex
import subprocess
import sys

def block(message):
    print(message, file=sys.stderr)
    sys.exit(2)

directory = os.getcwd()
approval = None
native = os.path.basename(sys.argv[1]) == "pre-commit"
if not native:
    event = json.load(os.fdopen(3))
    tool = event.get("tool_input", {})
    command = tool.get("command", tool.get("cmd", ""))
    if not re.search(r"\bgit\s+(?:(?:-C|-c)\s+(?:\"[^\"]*\"|'[^']*'|\S+)\s+)*commit\b", command):
        sys.exit(0)
    in_single = False   # 单引号内：所有字符字面，反引号安全
    in_double = False   # 双引号内：反引号 / $() 仍会命令替换
    i, n = 0, len(command)

    while i < n:
        c = command[i]
        if c == '\\' and not in_single:
            # 反斜杠转义下一个字符（单引号内反斜杠不转义）
            i += 2
            continue
        if c == "'" and not in_double:
            in_single = not in_single
            i += 1
            continue
        if c == '"' and not in_single:
            in_double = not in_double
            i += 1
            continue
        if not in_single and command.startswith(('`', '$('), i):
            block("提交命令包含命令替换，请用单引号包裹提交说明或改用 -F 文件。")
        i += 1
    if re.search(r"Co-Authored-By:|Generated with|noreply@(?:anthropic|openai)\.com", command, re.I):
        block("请删除提交说明中的 AI 署名后重新提交。")
    lexer = shlex.shlex(command, posix=True, punctuation_chars=";&|()<>")
    lexer.whitespace_split = True
    lexer.commenters = ""
    tokens = list(lexer)
    if "commit" not in tokens:
        sys.exit(0)
    if any(re.fullmatch(r"[;&|()<>]+", token) for token in tokens):
        block("请分开执行暂存与提交，在目标仓库单独运行 git commit，以便检查实际暂存内容。")

    args = tokens[tokens.index("git") + 1:] if "git" in tokens else []
    if "commit" not in args:
        sys.exit(0)
    before, after = args[:args.index("commit")], args[args.index("commit") + 1:]
    directory = tool.get("workdir") or event.get("cwd") or os.getcwd()
    while before:
        option = before.pop(0)
        if option == "-C" and before:
            directory = os.path.join(directory, before.pop(0))
        elif option == "-c" and before:
            setting = before.pop(0)
            if setting.startswith("dwy.testcodeConfirmed="):
                approval = setting.split("=", 1)[1]
        else:
            block("请在目标仓库单独执行 git commit，以便检查暂存区。")

    # 路径提交、-a 和交互式提交可在 hook 运行后改变提交内容。
    i = 0
    while i < len(after):
        arg = after[i]
        if arg in ("-m", "-F", "-C", "-c", "--message", "--file", "--reuse-message",
                   "--reedit-message", "--author", "--date", "--trailer", "--fixup", "--squash"):
            i += 2
            continue
        if (arg == "--" or not arg.startswith("-") or arg in ("--all", "--include", "--only",
                "--interactive", "--patch") or arg.startswith("--pathspec-from-file")
                or re.match(r"^-[^-]*[aipo]", arg) and not arg.startswith(("-m", "-F", "-C", "-c", "-S"))):
            block("请先单独 git add，再从暂存区提交，以便检查暂存内容。")
        i += 1

def git(*args, **kwargs):
    return subprocess.run(["git", "--literal-pathspecs", *args], cwd=directory,
                          stdout=subprocess.PIPE, **kwargs)

directory = os.fsdecode(git("rev-parse", "--show-toplevel", check=True).stdout.rstrip(b"\n"))
paths = git("diff", "--cached", "--name-only", "--diff-filter=ACMRT", "-z", check=True).stdout.split(b"\0")[:-1]

failed = False
placeholder = re.compile(r"unreleased|未发布", re.I)

def renamed_without_content_map():
    # 不带 pathspec 运行 -M，避免 pathspec 过滤掉原删除路径导致纯重命名被误判为新增文件。
    result = git("diff", "--cached", "--name-status", "-M", "-z", check=True).stdout.split(b"\0")
    unchanged = set()
    idx = 0
    while idx < len(result) and result[idx]:
        status = os.fsdecode(result[idx])
        if status.startswith(("R", "C")) and idx + 2 < len(result):
            old_path = os.fsdecode(result[idx + 1])
            new_path = os.fsdecode(result[idx + 2])
            if os.path.basename(new_path).lower() == "changelog.md":
                old = git("show", "HEAD:" + old_path, check=True).stdout
                new = git("show", ":" + new_path, check=True).stdout
                if old == new:
                    unchanged.add(new_path)
            idx += 3
        else:
            idx += 2
    return unchanged

unchanged_renames = renamed_without_content_map()

for path in paths:
    if os.path.basename(os.fsdecode(path)).lower() != "changelog.md":
        continue
    path = os.fsdecode(path)
    if path in unchanged_renames:
        continue
    diff = git("diff", "--cached", "--no-ext-diff", "--no-textconv", "-U0", "--", path, check=True).stdout.decode("utf-8", "surrogateescape")
    changed = set()
    for start, count in re.findall(r"^@@ -[\d,]+ \+(\d+)(?:,(\d+))? @@", diff, re.M):
        changed.update(range(int(start), int(start) + int(count or 1)))
    # 正文变化也校验所属版本，未触及的历史条目保持原样。
    heading = None
    for number, line in enumerate(git("show", ":" + path, check=True).stdout.decode("utf-8", "surrogateescape").splitlines(), 1):
        if re.match(r"^##\s+", line) or (re.match(r"^#{1,6}\s+", line) and placeholder.search(line)):
            heading = (number, line)
        if number not in changed or not heading or not line.strip():
            continue
        index, title = heading
        heading = None
        if title.startswith("## 版本规则") and not placeholder.search(title):
            continue
        version = re.search(r"(?<![\w.])v?\d+(?:\.\d+)+(?![\w.])", title)
        date = re.search(r"\b\d{4}-\d{2}-\d{2}\b", title)
        if version and date and not placeholder.search(title):
            try:
                datetime.date.fromisoformat(date.group())
                continue
            except ValueError:
                pass
        print(f"{path}:{index}: {title} 缺少有效版本号、日期或使用了占位标题。", file=sys.stderr)
        failed = True

if failed:
    print("日常提交移除本次占位记录；出版本时按已确认版本填写 ## [1.2.3] - YYYY-MM-DD。"
          "保留其他改动，修正后重新暂存并重试，禁止自行升版。", file=sys.stderr)
    sys.exit(2)

marker = (r"^[[:space:]]*(//+|/\*+|\*|#+|--|<!--)[[:space:]]*"
          r"(TESTCODE([[:space:]:：]|$)|MOCK[[:space:]]*([:：]|(\*/|-->)?[[:space:]]*$))")
hits = []
for start in range(0, len(paths), 64):
    result = git("grep", "--cached", "-n", "-I", "-i", "-E", "-e", marker, "--", *paths[start:start + 64])
    if result.returncode == 0:
        hits.append(os.fsdecode(result.stdout).rstrip())
    elif result.returncode != 1:
        block("暂存区读取失败，无法检查 TESTCODE 或 MOCK 标记。")
if hits:
    tree = git("write-tree", check=True).stdout.decode().strip()
    if native:
        approval = git("config", "--get", "dwy.testcodeConfirmed").stdout.decode().strip()
    if approval != tree:
        block("暂存文件含临时测试代码：\n" + "\n".join(hits)
              + "\n请移除整个测试片段并重新暂存，或向用户确认是否保留这些具体改动。"
              + "\n仅在明确同意后，用 git -c dwy.testcodeConfirmed=" + tree + " commit 提交。")
PY
