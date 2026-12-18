---
name: dwy-git
description: "Git 开发前和提交、推送、合并后轻量检查。准备 git commit、写提交消息、提交前检查、处理 pull 或 rebase 冲突时必须使用。查询代码是否进入主干、可删除分支、worktree 或 stash 遗留，以及整仓审计或发布前全量核对时使用。"
---

# Git 提交与分支审计

## 按任务选择流程

- 开发前、提交或推送后、合并前后，按[分支审计](references/audit.md)执行轻量检查（`--quick`）。同一阶段复用已有检查结果。
- 查询主干合入、分支清理、工作树遗漏、整仓审计或发布前核对时，按同一份审计规则全量检查。
- 仅开发或审计时到此为止。审计只读，不自动同步、提交、推送、合并或清理。
- 准备提交、写提交消息、提交前检查或处理 pull / rebase 冲突时，按下文执行相关步骤。仅在授权范围内修改仓库。

旧模板摘要仅供识别迁移时的历史托管文件，不作为独立 Rules 分发；提交流程以本 Skill 和当前项目要求为准。

任一步不通过：中止提交。项目按多人协作处理，本地未基于最新远程提交前，禁止产生新 commit。

## 1. 顺序

1. 拉取远程并处理完全部冲突
2. 安全写法检查
3. 盘点工作区，处置未跟踪文件，按范围暂存
4. 审查暂存改动中的临时代码并扫描敏感信息
5. Scope 与 message 格式
6. 删掉 AI 署名并提交
7. 仅版本提交按 `dwy-publish` 同步对应标签。所有提交均复查工作区并处理遗留项。

## 2. 先同步远程

未完成同步、冲突未清零：禁止 `git commit`。

先 fetch，再 rebase。工作区有未提交改动时带 `--autostash`，禁止为了拉代码丢弃本地改动。

```bash
git fetch origin
git pull --rebase --autostash
```

当前分支已设置上游时，上面两条即可。未设置上游但远程存在同名分支：

```bash
git fetch origin
git pull --rebase --autostash origin "$(git branch --show-current)"
```

无 `origin` 时，对实际存在的 remote 做同等操作。

冲突出现后：

1. 逐处消解 `<<<<<<<` / `=======` / `>>>>>>>`。
2. `git add` 已解决文件。
3. rebase 进行中用 `git rebase --continue`，不要另开 `git commit` 顶掉 rebase。
4. stash 弹出后再次冲突，同样消解并 `git add`。
5. 全库无冲突标记、无未结束的 rebase / merge，再做后面的检查。

禁止用 `git rebase --abort` / `git merge --abort` 躲冲突后直接提交。

只有这两种情况可以跳过同步，并在回复里写明原因：仓库没有任何 remote；`git fetch` 后当前分支在所有 remote 上都不存在同名分支。

| 情况 | 处理 |
| --- | --- |
| fetch / pull 网络失败 | 中止提交 |
| 仍有冲突标记或 rebase / merge 未结束 | 中止提交 |
| 已落后远程却未 rebase 完成 | 中止提交 |
| 改动很小、刚才拉过、先提交再拉、猜远程没人推 | 仍要先 fetch |
| 用 force push 顶掉远程 | 禁止用强推代替拉取 |

## 3. 命令写法

`git commit -m "..."` 会对双引号内容做 shell 展开。出现反引号或 `$(...)` 时，禁止直接使用双引号。

优先把 message 写进文件：

```bash
git commit -F /tmp/commit-msg.txt
```

message 内无单引号时，可以用单引号：`git commit -m 'feat: 支持 runConcurrent'`。

## 4. 工作区盘点与暂存

暂存前运行 `git status --short --untracked-files=all`，查看已暂存、未暂存和未跟踪的文件。开发与提交在同一任务时，开工前先记录工作区状态，结合本次实际操作区分已有改动和本次产物。按用户授权的提交范围逐项处理：

- **需要交付**：源码、正式测试和 fixture、迁移、锁文件、文档、团队共享配置等，按路径暂存。预期交付的文件未出现在状态里时，用 `git check-ignore -v -- <路径>` 排查是否被现有规则误忽略。暂存后核对 `git diff --cached`，避免漏交或带入无关改动。
- **只需在本地保留**：确认团队各环境都会生成且无需入库的产物时，用仓库 `.gitignore`，并将规则纳入本次提交。仅当前仓库副本使用的产物，用本地 `.git/info/exclude`。用 `git check-ignore -v -- <路径>` 验证规则命中。对 `.agent/`、`.codes/`、`.cloud/` 等工具目录，先核实实际用途，按具体路径忽略缓存、日志或会话状态，保留共享配置和示例。已跟踪文件不会因添加忽略规则而停止跟踪，涉及停止跟踪时先确认范围。
- **无关或归属不明**：保留用户原有改动。归属不明时列出具体路径和原因，已暂存的可疑内容先核对范围，再执行提交。不要为了让状态干净而批量暂存、忽略或删除。

## 5. 暂存区审查

每次提交前，AI 主动审阅 `git diff --cached`，包括新文件和配置变更。即使没有临时标记、hook 已通过，也要根据需求、调用方和实际启用的配置判断代码用途。例如，同一个模拟服务仅由自动化测试注入时可正常提交；若应用启动时把真实服务换成了它，即使类名没有 mock，也要指出哪些业务操作会得到模拟结果。固定返回值或成功提示本身不足以判定为临时代码，须核对其触发条件和预期行为。

发现临时测试、联调 mock 或调试残留时，暂停提交，列出文件位置、触发入口和实际影响，询问用户是否保留。已有具体疑点但查过上下文仍无法确定用途时，说明疑点并只问该项。“全部提交”等笼统授权不算确认。清理时移除整个临时行为；正式测试及其 mock、fixture 按正常流程提交。

启用 DWY 的 Claude Code / Codex 提交 hook 后，单独暂存，再单独提交。hook 在本次暂存的文件中检查注释行首的 `TESTCODE`、独占注释的 `MOCK` 或带冒号的 `MOCK: 说明` 标记，忽略大小写并支持中文冒号。用户明确同意保留时，使用 hook 给出的本次暂存树确认值重新提交；暂存内容变化后，重新展示并确认。未启用 hook 的入口仍须执行上述人工检查。

扫描敏感信息时同时检查暂存文件名和内容。

禁止提交：`.env*`、`*.pem`、`*.key`、`*.p12`、`*.pfx`、`*.jks`、`*.keystore`、真实数据的 `*.sql`、`*.dump`、`*.sqlite`、敏感表的 `*.xlsx` / `*.csv`、`*.log`、`pgdata/`、`cache/*.json`。

禁止内容：`sk-` 开头的 API Key、`AKIA` 开头的 AWS Key、`ghp_` GitHub Token、`password=`、`token=`、`secret=`、明文数据库连接串、私钥头、`IP:端口`、`ssh user@ip`。

`.env.example`、环境变量读取方式、`localhost` / `127.0.0.1` 示例连接串可以留。

命中后停止，输出 `文件名:行号:命中片段` 和改法（`.gitignore`、改环境变量、换占位符）。用户确认后才能继续。用户强制提交时，message body 追加 `GIT-SECURITY: 用户已确认提交此内容`。

## 6. 范围与 message

先看 `git diff --cached`。一条 subject 说不清这次改动，就拆 commit。

格式：`<type>(<scope>): <subject>`，或 `<type>: <subject>`。破坏性变更写成 `feat!:` / `fix!:`（有 scope 时 `feat(<scope>)!:`），body 加 `BREAKING CHANGE: ...`。

`type` 只使用：`feat`、`fix`、`refactor`、`chore`、`docs`、`test`、`perf`、`style`、`ci`。

Scope 按变更模块和仓库现有习惯。单模块优先加 scope。跨模块可以不加。归不稳时宁可不加，不新造一套 scope。

`subject`：中文动宾短语，不超过 72 字符，不用句号，不含 emoji。body 只写为什么。

示例：

- `feat(eui): 添加 Image 组件懒加载支持`
- `refactor(backend): 提取分页逻辑为共享工具`
- `fix(eui)!: 重构 EDialog open 属性为 v-model:open`

## 7. AI 署名

提交前看完整的 commit 命令和 message 文件。有 AI 署名就删掉再提交。环境会自己往命令里塞署名（例如 `Co-authored-by: Cursor <cursoragent@cursor.com>`），看见就去掉。

hook 会拦：`Co-Authored-By:`、`Generated with`、Claude / ChatGPT / GPT / Copilot / Cursor 等产品名、`noreply@anthropic.com`、`noreply@openai.com`。

名单里没有的，提交前自己判断。一行只要是在给 AI 工具、模型、Agent、机器人署名，或声明这段提交由 AI 生成、协助、代写，就删。人写的正常说明留着。

不要加 `--trailer`，不要多一条 `-m` 放署名，不要把署名留在 `-F` 的文件里。hook 拦住之后删掉再交，不绕过 hook。

## 8. 提交后复查

### Changelog 与版本 tag

先结合用户要求和项目上下文判断是否出版本。日常功能开发、修复、重构、测试及普通提交推送无需创建、更新或补查 Changelog，不因缺少记录拦截提交，不自动升版或打 tag。提交数量、分支名、文件名或改动了 Changelog 均不能单独认定为版本提交。用户明确要求单独编辑记录时仅按要求编辑。

- **版本提交**：按 `dwy-publish` 集中核对上版以来的变更，强制检查版本来源和完整的 Changelog 条目。根据授权目标选择标签类型，先核对本地和远端，再提交并按该 Skill 的 `references/git-tag.md` 创建或复用带注释的标签，回读提交和注释。不得为发版自动创建分支。
- **删除或改号**：删除版本条目时同步删除对应本地 tag，改号按删除旧版本与新增新版本处理。普通 Changelog 编辑授权不包含删除或覆盖远端 tag。远端存在对应 tag 时，先核对仓库的历史版本规则并取得针对该 tag 的明确删除授权，再同步处理。仓库要求保留已交付 tag 时，保留对应的版本条目。
- **推送**：明确区分分支和 tag 的推送范围，普通分支推送禁用自动跟随 tag。仅在获授权时推送指定 tag，若推送触发发布或部署，还须按 `dwy-publish` 核对发布授权及闸门。完成后重新核对本地和本次授权操作的远端对应关系，报告 tag 是本地保留、已推送还是已删除。

### dwy-shared 模板刷新

仅在 dwy-shared 源仓库交付 Skill 模板变更或发布基础库时执行。按授权推送 `develop` 并核对远端提交后，在仓库根运行 `dwy refresh`。先核实模板来源，本地来源会读取未提交改动，保留用户已有修改。将本次涉及的共享 Skill 文件及已启用的全局入口与远端提交逐一比对，不能只看退出码。刷新失败或内容不符时停止后续发版，修复后复核。无需为刷新新增启用项。

### 工作区

提交、推送或合并后按轻量审计结果分别说明本地提交、远端分支和远端主干的状态，提醒可清理项。

再次运行 `git status --short --untracked-files=all`。本次任务遗留的交付文件继续走暂存、审查和提交，需保留的本地产物按上述规则处理。拆分提交时在最后一笔提交后核对本次任务的全部文件。交付时说明仍留在工作区的无关改动或归属待确认的文件及其原因。
