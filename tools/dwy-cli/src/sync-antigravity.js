import fs from 'fs-extra'
import path from 'node:path'
import { isDeepStrictEqual } from 'node:util'

/** 每个提交检查独占一个命名组，其他组由用户管理。 */
function antigravityGroup(root, name) {
  const file = path.join(root, 'hooks', name).replaceAll("'", "'\\''")
  return { PreToolUse: [{ matcher: 'run_command', hooks: [{ type: 'command', command: `bash '${file}'`, timeout: 30 }] }] }
}

/** 仅识别完整注册，避免将同名用户组当作托管组清除。 */
export function registeredAntigravityHook(config, root, name) {
  const group = config[`dwy-${name}`]
  return isDeepStrictEqual(group, antigravityGroup(root, name))
}

// Antigravity 忽略非零退出码。将原脚本作为固定源码执行，工具输入仅通过 stdin 传递。
const header = '#!/bin/bash\n# dwy Antigravity PreToolUse\n'

/** 避免覆盖同名手写脚本，移除时也要检查归属。 */
export async function assertAntigravityScripts(paths, root) {
  for (const file of paths) {
    if (path.dirname(file) !== path.join(root, 'hooks') || !await fs.pathExists(file)) continue
    if (!(await fs.readFile(file, 'utf8')).startsWith(header)) throw new Error(`保留非托管 Antigravity 脚本：${file}`)
  }
}

function adaptHook(source) {
  return `${header}exec python3 - "$0" 3<&0 <<'DWY_PY'
# -*- coding: utf-8 -*-
import json, os, subprocess, sys

try:
    event = json.load(os.fdopen(3))
    args = event["toolCall"]["args"]
    command = args["CommandLine"]
    if not isinstance(command, str) or not command.strip():
        raise ValueError("invalid CommandLine")
    cwd = os.path.abspath(os.path.join(event["cwd"], args.get("Cwd") or "."))
    payload = {"tool_input": {"command": command, "workdir": cwd}, "cwd": cwd}
    env = os.environ.copy()
    env.pop("CLAUDECODE", None)
    env.pop("CLAUDE_PROJECT_DIR", None)
    result = subprocess.run(["bash", "-c", ${JSON.stringify(source)}], input=json.dumps(payload),
                            text=True, capture_output=True, cwd=cwd, env=env, timeout=25)
    if result.returncode == 0:
        response = {"decision": "allow"}
    elif result.returncode == 2 and os.path.basename(sys.argv[1]) == "pre-git-commit-sensitive-check.sh":
        response = {"decision": "force_ask", "reason": "暂存区疑似含敏感信息，请检查暂存差异，确认无真实凭据后再允许提交。"}
    else:
        response = {"decision": "deny", "reason": (result.stderr or result.stdout).strip() or "dwy 提交检查失败"}
except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired):
    response = {"decision": "deny", "reason": "dwy 无法读取命令或运行提交检查"}
print(json.dumps(response))
DWY_PY
`
}

/** 只修改当前计划覆盖的脚本和命名组，保留用户配置。 */
export async function syncAntigravityHooks(root, config, names, hooks, paths) {
  const file = path.join(root, 'hooks.json')
  for (const name of names) {
    if (registeredAntigravityHook(config, root, name)) delete config[`dwy-${name}`]
  }
  for (const { name } of hooks) {
    const previous = config[`dwy-${name}`]
    if (Object.hasOwn(config, `dwy-${name}`)) {
      // 项目移动后仅替换结构完全一致、指向原项目同名脚本的注册。
      const command = previous?.PreToolUse?.[0]?.hooks?.[0]?.command
      const oldRoot = typeof command === 'string' && command.match(/^bash '(\/.*\/\.agents)\/hooks\/[^/]*'$/)?.[1]
      if (!oldRoot || path.basename(root) !== '.agents' || !registeredAntigravityHook(config, oldRoot.replaceAll("'\\''", "'"), name)) {
        throw new Error(`Antigravity Hook 组名冲突：dwy-${name}`)
      }
    }
    config[`dwy-${name}`] = antigravityGroup(root, name)
  }
  for (const { name, sourcePath } of hooks) {
    await fs.outputFile(path.join(root, 'hooks', name), adaptHook(await fs.readFile(sourcePath, 'utf8')))
  }
  if (Object.keys(config).length) await fs.outputJson(file, config, { spaces: 2 })
  else await fs.remove(file)
  for (const dest of paths) {
    if (dest !== file && !hooks.some(hook => hook.name === path.basename(dest))) await fs.remove(dest)
  }
}
