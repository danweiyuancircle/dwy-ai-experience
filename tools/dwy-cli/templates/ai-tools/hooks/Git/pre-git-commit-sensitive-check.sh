#!/bin/bash
# PreToolUse Hook（Claude Code / Codex 共用）：git commit 前检查暂存区新增行是否含敏感数据。
# 命中后交给用户确认放行：
# - Claude Code：输出 permissionDecision=ask，由用户在确认框放行或拒绝。
# - Codex：不支持 ask，阻断并给出绑定当前暂存树的确认值；用户同意后用
#   git -c dwy.sensitiveConfirmed=<tree> commit 重新提交，暂存内容一变确认即失效。

INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | python3 -c 'import sys,json; t=json.load(sys.stdin).get("tool_input",{}); print(t.get("command", t.get("cmd","")))')

printf '%s' "$CMD" | grep -q 'git commit' || exit 0

STAGED=$(git diff --cached --diff-filter=ACMR --name-only 2>/dev/null)
[ -z "$STAGED" ] && exit 0

# 敏感数据匹配模式（赋值/上下文形式，避免类名/变量名裸词误报）
PATTERNS=(
    # 口令/密钥/令牌赋值（词 + :或= + 引号值；PairingSecret / clientSecret 等标识符不命中）
    "(password|passwd)[[:space:]]*[:=][[:space:]]*[\"'][^\"']{4,}"
    "secret[[:space:]]*[:=][[:space:]]*[\"'][^\"']{8,}"
    "api[_-]?key[[:space:]]*[:=][[:space:]]*[\"'][^\"']{8,}"
    "(access|auth)[_-]?token[[:space:]]*[:=][[:space:]]*[\"'][^\"']{8,}"
    "client[_-]?secret[[:space:]]*[:=][[:space:]]*[\"'][^\"']{8,}"
    "[Bb]earer[[:space:]]+[a-zA-Z0-9._-]{20,}"

    # 含凭证的连接串（scheme://user:pass@host）
    "://[a-zA-Z0-9_.-]+:[^@[:space:]/]{3,}@"

    # 私钥文件块
    "-----BEGIN (RSA |EC |DSA |OPENSSH )?PRIVATE KEY"

    # 平台 Token（格式高特异，裸匹配）
    "sk-[a-zA-Z0-9]{20,}"        # OpenAI
    "ghp_[a-zA-Z0-9]{36}"        # GitHub
    "AKIA[0-9A-Z]{16}"           # AWS
)
REGEX=$(IFS='|'; echo "${PATTERNS[*]}")

# 只扫「新增行」。必须开启重命名检测：逐文件 diff 会把移动的旧文件整份算作新增，误报历史测试数据。
# 跳过文档/规则类文件(.md/.mdc/规则/hook 本身)——它们写的是「如何检测凭证」的模式说明，非真凭证。
RESULT=$(git diff --cached -M --diff-filter=ACMR -U0 --no-color 2>/dev/null | awk -v re="$REGEX" '
    /^\+\+\+ / { file = substr($0, 7); skip = (file ~ /\.(md|mdc|txt)$|rules\/|\/hooks\/|sensitive-check/); next }
    /^@@/ { split($3, a, ","); line = substr(a[1], 2) + 0; next }
    /^\+/ { if (!skip && tolower($0) ~ tolower(re)) print file ":" line ": " substr($0, 2); line++ }
')
[ -z "$RESULT" ] && exit 0

TREE=$(git write-tree)
MESSAGE="暂存区新增行疑似含敏感数据：
${RESULT}
确认均为测试或示例数据后再放行；真凭证请改用环境变量或占位符。"

if [ -n "$CLAUDECODE" ] || [ -n "$CLAUDE_PROJECT_DIR" ]; then
    printf '%s' "$MESSAGE" | python3 -c 'import sys,json; print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": sys.stdin.read()}}, ensure_ascii=False))'
    exit 0
fi

printf '%s' "$CMD" | grep -q "dwy.sensitiveConfirmed=$TREE" && exit 0
echo "$MESSAGE" >&2
echo "向用户确认后，用 git -c dwy.sensitiveConfirmed=$TREE commit 提交。" >&2
exit 2
