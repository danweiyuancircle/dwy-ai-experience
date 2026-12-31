# dwy 配置同步

`dwy` 与 `dwy sync` 使用同一交互流程。首次安装运行 `npm install -g create-dwy@latest`，进入项目目录后运行 `dwy`；用户主目录只能选择全局范围。

## Zsh 命令补全

在 `.zshrc` 中已有的 `compinit` 或 Shell 框架初始化之后加入下面这行。若尚未初始化补全，先执行 `autoload -Uz compinit` 和 `compinit`。

```zsh
source <(dwy completion zsh)
```

打开新的 Zsh 终端，输入 `dwy` 和空格，再按 Tab 查看顶层子命令。输入 `dwy ref` 后按 Tab 可补成 `dwy refresh`。

## 基础库 Skills

Python 基础库统一选择 `dwy-python-appkit`，覆盖 EAPI、认证、支付、通知和设备指纹；Vue 基础库统一选择 `dwy-vue-appkit`，覆盖 EUI、EKIT、EAdmin 和 EAuth。各包接入资料及版本记录在入口的 `references/` 下，按任务读取，不再逐包选择 Skill，也不要求安装全部基础包。

入口更新不等于项目依赖升级；使用时逐包核对实际来源、版本/提交与公开 API。用 `dwy refresh` 清理旧模板中的受管入口，用 `dwy sync` 选择需要启用的新入口。

## 交互顺序

1. 选择当前项目或全局范围。
2. 选择 Skills。
3. 选择 AGENTS.md 通用规范，默认启用。
4. 选择 Hooks，默认启用。
5. 最后选择 CLI。首次只选 Codex；后续恢复当前范围同步过的受支持 CLI 和有效旧托管入口。
6. 按最终 CLI 重新核算全局覆盖，预览实际写入、迁移、备份和清理。
7. 确认后执行，完成页显示实际结果。

**Antigravity** 支持 Skills、通用规范和 Hooks，沿用 [Google 官方目录](https://antigravity.google/docs/customization-discovery/)。

| 内容 | 全局 | 项目 |
|---|---|---|
| Skills | `~/.gemini/config/skills` | `.agents/skills` |
| 通用规范 | `~/.gemini/AGENTS.md` | `AGENTS.md` |
| Hooks | `~/.gemini/config/hooks.json` | `.agents/hooks.json` |

项目 Skills 与 Codex 共用，同名 Skill 只建一个链接。只要其中一个平台仍需项目入口，另一个平台改用全局时就会保留该链接。

两个 Git 提交 Hook 依赖 Bash、Python 3 和 Git。Antigravity 通过 [PreToolUse](https://antigravity.google/docs/hooks/) 匹配 `run_command`。Hooks 使用本机脚本路径，移动项目后重新执行 `dwy sync`。只选择 Antigravity 不会新增独立 Rules。

- `pre-git-commit-check.sh` 检查命令替换、AI 署名、暂存区的临时测试标记和版本记录。临时测试代码需单独确认，确认只对同一暂存树生效，不能跳过其他检查。
- `pre-git-commit-sensitive-check.sh` 独立检查疑似敏感信息，保留各平台的人工确认流程。

使用包含合并逻辑的 CLI 执行 `dwy refresh` 时，已登记的旧提交检查会迁移到合并脚本，个人 Hook 保留。

Changelog 检查只读取暂存区。新增或修改的二级版本标题及其正文必须归属带版本号和有效日期的条目，例如 `## [1.2.3] - 2026-12-16`。拦截后由执行提交的助手按任务范围修正并重新暂存，Hook 不改文件、不决定版本。可将 `tools/dwy-cli/templates/ai-tools/hooks/Git/pre-git-commit-check.sh` 链接为仓库的可执行 `pre-commit`，已有钩子时保留原有检查。原生入口只能检查暂存区的临时测试标记和版本记录，命令替换和署名检查依赖执行前的 AI 工具入口。

不再单独选择内容类型。Skills 用左右键切分类、上下键移动、Space 勾选、`a` 全选或清空当前分类；Enter 确认当前步骤，Esc 或 Ctrl+C 取消。

`dwy sync --show-hidden` 在选择页显示「隐藏」Tab。自媒体、产品 0 到 1 和内容创作归入该 Tab。HarmonyOS 在普通选择页的 `HarmonyOS` 分类。普通同步保留已启用的隐藏 Skill，`dwy refresh` 仍会更新它们。维护模板时，将 Skill 目录移入或移出 `tools/dwy-cli/templates/ai-tools/skills/_hidden/` 即可改变可见性，保持 Skill 目录名即可保留已有安装记录。更新目录只需分发模板。旧 CLI 会把 `_hidden` 显示成普通分类，升级后才支持默认隐藏。

鸿蒙开发 Skill 的历史 Rules 原文随目录迁移保留原文件名和内容，供 `dwy sync` 比对并清理未修改的 Claude Rules。开发指导以该 Skill 入口链接的资料为准。

「部署」Tab 包含 Docker 工程规范、部署优先、镜像源和部署巡检。

所有 Android Skills 归入一个 `Android` Tab，每项只显示一次。`[通用]` 包含通用开发、架构、Java、Kotlin 和 XML。按模块依赖选择 `[AndroidX] dwy-androidx` 或 `[Support] dwy-android-support`，使用 Compose 时再勾选 `[Compose] dwy-android-compose`。前缀仅用于显示，已安装的 Skill 保留原名和勾选状态。`a` 作用于整个 Android Tab 的可选项。

同步前检查 GitHub `develop` 模板，首次获取可能需要等待。确认前只更新本地模板缓存，不改项目配置、全局配置或已安装共享 Skills；写入目标、迁移、刷新和清理均在确认后执行。

## 全局覆盖与移除

项目检测到有效全局通用规范，或全部所需 Hooks 都有有效全局注册时，完全跳过对应操作页，不重复写入。Hook 是否有效同时检查脚本、事件、matcher 和完整命令注册，不能只看文件存在。
同步或刷新 Hooks 时，有效全局 Hook 会接管同名 dwy 项目 Hook。项目脚本和注册会一并清理，包括旧版本仅残留的注册。个人命令保留。项目 `.codex` 与 `CODEX_HOME` 共用同一目录时，只维护这份全局配置。

项目 AGENTS.md 由多个 CLI 共享。任一适用 CLI 已有有效的 dwy 全局通用规范时，项目继承全局规范并清理重复基线；最终选择中缺失全局规范的 CLI 会在预览中提示，需要另行选择全局范围补齐，不借项目流程改写全局。手写 AGENTS.md 本身不代表已安装 dwy 全局规范。旧 Rules 托管块与通用规范独立处理，迁移时保留手写内容。

Skills 副本集中在用户目录的 `.dwy/skills`，项目和全局通过目录链接使用。项目选择页将已被全部适用 CLI 的有效全局入口覆盖的 Skills 标注为“全局已启用”并禁选；部分 CLI 已覆盖时仍可选，只为缺少全局入口的 CLI 安装项目链接。主交互先选择 Skills，最后按实际 CLI 重新核算全局覆盖并去重。项目同步不借补入口刷新其他 CLI 正在使用的全局同名共享内容；可刷新共享项的预览明确说明所有同名链接会同时生效。

取消已有 Skills 勾选，或关闭通用规范 / Hooks，只移除当前范围的托管内容。项目操作不移除全局配置，也不改写有效全局提供者。全局启用时会预览当前项目重复项的清理；全局移除不会自动向项目补装。真实目录先备份到同步根的 `.dwy/skill-backups`。

技术栈和开发流程规范改为按需安装的 Skills，不再分发 Rules。项目同步检测到可识别的旧托管 Rules 时，在预览确认后清理对应托管块，不因旧规则自动选择 Skills；由用户自行选择。`.claude/rules` 的旧文件仅在内容与可核实的原模板完全一致时自动清理；不一致或无法核实的文件保留。Cursor 不再提供同步入口，原有 Cursor 配置保留。

推荐按项目选择语言开发、架构、平台或 API Skill，再选择实际使用的基础库 Skill。版本索引只适用于标明的包版本；依赖范围不代表已安装版本，具体接口以项目安装源码及匹配版本为准。

沿用现有做法的常规开发、修复、重构和补测试默认直接处理。首次接入技术能力、升级或迁移 API、遇到影响实现的技术疑问、现有方案不足，或用户要求查找工具时，使用 `dwy-tech` 核实相关部分。技术栈或开源库选型咨询、新增或升级运行时依赖、选择基础镜像、核查开源许可也使用该 Skill。

触发不代表必须重新搜索：本轮已核实且覆盖当前能力的来源、版本、权限和限制直接复用；历史记录先核对本次适配，缺少或已变化的部分再检索。找到新工具后，先展示来源、版本、安装范围及风险，用户明确确认后才安装；非官方候选还须核实开源、广泛使用和安装来源，证据不足不安装。新增 Skill 在 `dwy sync` 中选择启用；`dwy refresh` 只刷新已有启用项，共享库中有副本不代表项目或全局已启用。触发规则由模型判断执行，同步测试通过不代表实际会话一定触发。

## 短名称与按需发现

先升级到 create-dwy 0.50.0 或更高版本，首次用 `dwy refresh --workspace <开发目录>` 发现历史项目。旧版 CLI 可能把改名的入口当作退役项清理。手动调用和自定义规则按[名称对照表](#skill-名称迁移)更新。曾在镜像源 Skill 目录自定义 `preference.json` 的用户，刷新前先保存文件，按需迁到新目录。

开发用 `dwy-dev` 评估任务依赖和并行收益，主代理负责集成验收。测试、调试、安全、性能和生产运行分别按需选用 `dwy-test`、`dwy-debug`、`dwy-security`、`dwy-performance`、`dwy-ops`。新增项通过 `dwy sync` 主动启用。

每个 Skill 在自己的正文或配套资料里维护所需的第三方引用。执行任务时，AI 优先复用已有入口，缺少时从该 Skill 指明的来源安装所需单项，确认可发现并读取后再用。平台官方 Skill 由对应平台规范按实际 SDK 和环境查找。同步命令不下载第三方依赖，团队工具清单和个人收藏均无需登记这些引用。

### Skill 名称迁移

32 个公开 Skill 简化名称。先升级至支持本轮映射的 CLI，再刷新已启用项。手动调用和外部规则需改用下表新名。隐藏的产品规划流程保持原名。

| 原名称 | 新名称 |
|---|---|
| `dwy-product-principles` | `dwy-product` |
| `dwy-requirements-analysis` | `dwy-requirements` |
| `dwy-release-planning` | `dwy-roadmap` |
| `dwy-task-management` | `dwy-task` |
| `dwy-technology-selection` | `dwy-tech` |
| `dwy-product-ui-guidelines` | `dwy-ui` |
| `dwy-development-workflow` | `dwy-dev` |
| `dwy-project-audit` | `dwy-audit` |
| `dwy-project-architecture-overview` | `dwy-project-map` |
| `dwy-project-key-note` | `dwy-notes` |
| `dwy-external-delivery-doc` | `dwy-docs` |
| `dwy-client-stability` | `dwy-stability` |
| `dwy-logging-guidelines` | `dwy-logging` |
| `dwy-git-commit` | `dwy-git` |
| `dwy-github-action-publish` | `dwy-github-actions` |
| `dwy-ios-app-store-release` | `dwy-app-store` |
| `dwy-deploy-first` | `dwy-deploy` |
| `dwy-mirror-source` | `dwy-mirrors` |
| `dwy-apifox-update` | `dwy-apifox` |
| `dwy-android-development` | `dwy-android` |
| `dwy-android-support-only` | `dwy-android-support` |
| `dwy-androidx-only` | `dwy-androidx` |
| `dwy-ios-development` | `dwy-ios` |
| `dwy-macos-development` | `dwy-macos` |
| `dwy-swift-development` | `dwy-swift` |
| `dwy-build-cache`、`dwy-macos-local-debug`、`dwy-apple-local-debug`、`dwy-apple-debug` | `dwy-debug-build-run`（create-dwy 0.49.0 起，按任务和目标环境读取资料。原 Apple 调试脚本移到新 Skill 的 `scripts` 目录） |
| `dwy-flutter-development` | `dwy-flutter` |
| `dwy-dart-development` | `dwy-dart` |
| `dwy-harmony-development` | `dwy-harmony` |
| `dwy-python-development` | `dwy-python` |
| `dwy-python-fastapi` | `dwy-fastapi` |
| `dwy-vue-development` | `dwy-vue` |

## 远端模板与共享 Skills 更新

使用以下命令查看、设置或清除本地来源；路径可以是源码仓库或模板目录，含空格时加引号：

```bash
dwy source
dwy source /path/to/dwy-shared
dwy source --clear
```

设置保存在用户目录 `~/.dwy/template-source.json`，也可以直接编辑：

```json
{ "localPath": "/path/to/dwy-shared" }
```

同步优先读取本地模板，包括尚未提交的修改；它不会自动拉取本地仓库的 Git 更新，也不保证本地内容与远端一致。配置不可用时提示并回退到 GitHub；`DWY_HOME` 指定时配置位于该目录。

没有有效本地配置时，从公开仓库 `https://github.com/danweiyuancircle/dwy-ai-experience.git` 的 `develop` 分支获取 `tools/dwy-cli/templates/ai-tools`。已获取的 Git 对象和验证后的模板缓存保存在用户目录 `.dwy`，更新时复用；网络失败时优先使用有效缓存，无有效缓存才回退当前 CLI 随包模板，并显示提示。环境变量 `DWY_TEMPLATE_SOURCE_DIR` 仍有最高优先级，指定的目录不存在时直接报错。

远端更新需要本机 Git 和可访问 GitHub 的网络；首次获取较慢时会显示进度。成功检查后显示当前模板对应的仓库提交时间（含时区）；无法读取提交时间时显示未知。无法获取最新版本时，提示中的缓存或随包版本可能落后，不应当成已同步到最新。

Skills 新增或变更推送到 `develop` 后，无需为内容变更单独发布 CLI；下次运行同步或 `dwy refresh` 会检查最新模板。CLI 程序自身改变仍需通过 CLI 更新交付。

| 入口 | 用途 |
| --- | --- |
| `dwy` / `dwy sync` | 获取最新模板，确认后同步所选配置，并刷新本次所选、需由当前范围提供的共享 Skills |
| `dwy refresh` | 无交互获取最新模板，更新全部 dwy 共享 Skills，刷新全局和当前项目已有的 Skills、通用规范、Hooks 和仍可用的 Rules，其他已登记项目只处理 Skills 和 Hooks |
| `dwy refresh --workspace <目录>` | 递归发现并记住开发目录，多个目录重复传入此参数 |
| `dwy refresh --current` | 限定共享库、全局和当前项目，不扫描其他项目，不与 `--workspace` 同用 |
| `dwy refresh --dry-run` | 只预览计划，可与上述任一范围组合，不写入配置、共享库或登记表 |
| `dwy upgrade` | 更新到 npm 最新正式版程序，并执行 `dwy refresh` |
| `dwy migrate` | 迁移当前项目已有托管 Skills，真实目录先备份，无需重新勾选 |

`dwy upgrade` 默认从 npm 官方源查询并安装同一精确版本，避免本机镜像的 `latest` 滞后；显式设置 `npm_config_registry` 时查询与安装都使用该源，不修改用户的 registry 配置。安装后回读当前 PATH 中的 `dwy --version`，版本一致才刷新并报告成功；刷新失败单独报错。

### 一次刷新多个项目

首次可先运行 `dwy refresh --dry-run --workspace ~/projects --workspace ~/work` 查看计划。去掉 `--dry-run` 执行并记住工作区。此后在任意目录运行 `dwy refresh` 即可，无需进入各项目。预览列出候选操作，实际变更以执行前后的内容比较为准。

- 项目同步、迁移和刷新成功后，CLI 将有托管记录的项目绝对路径登记到 `~/.dwy/projects.json`。项目选择仍由各项目的 `.dwy/sync-state.json` 保存。
- 只在指定工作区发现旧项目，识别同步记录、指向本机共享库的同名链接（含断链）和可确认归属的 Hook 注册。跳过目录链接、隐藏子目录、依赖、构建产物和备份目录。新位置在工作区内时下次自动发现，暂时不可访问的路径保留并提示。
- 全部模板 Skills 先更新到共享库，只有原本启用的项目入口参与迁移。模板中的 `tools/dwy-cli/templates/ai-tools/skill-migrations.json` 将旧名映射到目标名称数组。重命名使用单个目标，合并时多个旧名指向同一目标，拆分时列出多个目标。保留历史映射以支持跨版升级，迁移遇到循环或缺失目标时报告错误。
- 已启用的 Hooks 按平台修复，清理重复注册、错误范围、孤立注册和已经退役的受管脚本。项目继承有效的全局 Hooks。保留个人命令、第三方注册及禁用设置。其他项目的 Rules 和通用规范不变。
- 刷新无需交互。先迁移各项目再清理退役共享副本，无法确认归属的旧目录保留，内容与旧共享副本一致的真实目录先备份。项目失败时继续其余项目并返回非零退出码，修复后可重跑。局部刷新、存在未检查项目或刷新失败时保留旧共享副本。模板更新失败回退时暂停迁移和清理。主动增删启用项使用 `dwy sync`。

刷新前后按实际内容比较，分别列出共享 Skills、全局及各项目各 CLI 的新增、更新、移除项及完整目标路径；没有变化时显示“无变更”。Skill 目录内正文、引用资料、脚本等任一文件新增、修改、删除或执行权限变化都会将该 Skill 列为更新；仅修改时间变化不计入。软链接只比较指向，共享内容变化在共享 Skills 中报告一次。报告不打印文件正文；模板已移除但仍保留的旧副本单独提示，不计为删除。

产品流程 Skill 只声明 `pm-skills`、`superpowers` 的依赖名称和来源，由 AI 在使用时检查宿主已安装的 Skill/插件，缺失时按已有授权和项目工具安装规则处理。`dwy sync`、`dwy refresh` 和 `dwy upgrade` 均不下载、更新或删除这些外部依赖；已有副本及其许可证、版本记录保留，不固定安装目录或上游版本。

用户主动管理第三方 Skills / Plugins 时使用 `dwy skills`：全局收藏写在 `~/.dwy/skills-catalog/catalog.json`，安装 / 更新 / 卸载调用官方 `npx skills`、`claude plugin` 或 `codex plugin`，dwy 本身不下载或复制第三方内容。换机可 `dwy skills catalog export` → 新机 `import` → `install --all`。dwy 模板 Skills 仍只由 `dwy sync` / `refresh` / `migrate` 管理。

在项目目录执行可同时更新当前项目和全局。其他项目的共享 Skills 链接自动生效；项目独立规范、Hooks 和 Rules 需进入对应项目执行，不扫描其他目录。全局 Skills 增删、通用规范和 Hooks 启停、历史内容清理仍使用 `dwy sync`。

已有会话可能缓存 Skill 内容，需要重新加载。个人 Skills、Rules、Hooks 不参与 `dwy migrate`；脚本层的 sync / migrate 接口仍须显式指定范围，不从上一次交互猜测。

### 第三方工具共享清单

`dwy tools`（或 `dwy tools list`）每次从仓库 `develop` 读取 [third-party-tools.json](../third-party-tools.json)，列出条目 ID、用途和来源。清单推送后，支持该命令的设备无需升级 CLI 即可读取新内容。编辑时可以在仓库根目录用 `dwy tools --file third-party-tools.json` 预览。

在新设备上运行 `dwy tools install karpathy-guidelines github-cli`，按需指定一个或多个 ID。CLI 先展示上游说明和安装命令，经交互确认后执行。安装到 Codex 的 Skill 和 MCP 使用当前设备的用户配置。MCP 注册以后仍按上游说明完成必要的认证。

清单顶层为 `version: 1` 和 `entries` 数组。每项使用唯一的 `id`、下表的 `kind`、指向上游安装说明的 HTTPS `url`，可填写单行 `note` 说明用途。

| `kind` | 条目字段 | 安装方式 |
| --- | --- | --- |
| `skill` | `source` 为 GitHub 的 `owner/repo`，`skill` 为要安装的名称 | 用 `npx skills` 安装到 Codex 全局 |
| `codex-mcp` | `source` 为 HTTPS MCP 地址，由域名、可选端口和普通路径组成 | 用 `codex mcp add` 注册流式 HTTP 服务 |
| `brew` | `source` 为 Homebrew 公式名 | 用 `brew install` 安装，已安装的旧版本可能按 Homebrew 行为升级 |
| `guide` | 只需提供上游说明的 `url` | 输出文档链接，按上游步骤处理 |

新增条目只改清单。清单是公开文件，凭据和本机路径留在用户配置中。共享清单安装与本机 `dwy skills` 收藏独立。
