

## 分支与工作目录

- `develop` 为唯一主干，开发、提交和发版 tag 都在 `develop` 上完成；历史 `master` 仅保留，不再合入。
- 默认直接在仓库主工作目录的 `develop` 上修改，不另建功能分支或额外 worktree；用户明确要求时例外。
- 分支整合不重写已交付的语义化标签，也不自动删除既有分支或 worktree。

## macOS 与 iOS 本地验证

- 本仓库的 macOS、iOS 修改（含 AppleAppKit 共享代码）统一使用本机 Apple Silicon 和完整 Xcode 27 编译、测试、打包和验收。此规则优先于通用的多平台打包要求，禁止通过 GitHub Actions 执行或补跑 Apple 构建与验证。
- macOS 修改运行 `bash foundations/apple/scripts/verify-macos.sh`，iOS 修改运行 `bash foundations/apple/scripts/verify-ios.sh`。共享代码修改及 AppleAppKit 发版前两项都要运行。
- 按改动在本机、模拟器或真机验证实际行为。分别报告编译、签名、安装和运行结果，真机 SDK 编译通过不代表真机验收通过。本地验证受阻时说明原因和未验证项。
- GitHub 继续托管源码和 SwiftPM 语义化标签。npm、PyPI 发布及其他非 AppleAppKit 工作流沿用原流程。

## Apple 功能图标

- macOS、iOS 的基础控件、业务组合、Playground 和模板统一使用 ELucide 的 Lucide SVG。独立功能图标用 `EIcon("refresh-cw")`，普通图片用 `EImage`。按钮等组件的 `systemImage` 参数传已收录的 Lucide 小写短横线名称。需要原生图片或标签时用 `Image(lucide:)`、`Label(_:lucide:)`。缺图先补共享资源，禁止直接使用 SF Symbols、emoji 或另引一套功能图标。
- 品牌 Logo、应用原图、用户内容与系统控件自行绘制的标记保留原样。修改后运行 `python3 -B -m unittest discover -s foundations/apple/Tests -p "test_lucide_icons.py"`，再按平台完成验证。

## 源码与公开包分发

GitHub 源码仓库公开；npm 与 PyPI 安装包公开发布，允许任何人安装使用。所有 registry 发布必须由 `.github/workflows/publish-*.yml` 使用 OIDC 完成，不使用长期发布 token。发布前验证实际仓库可访问；根工作区保留 `private: true`，可发布 npm 包使用公开 access，Python 包不得包含禁止上传的 Private classifier。`.github/workflows/private-release.yml` 保留跨包 CI 与可选 GitHub 快照，不作为唯一分发渠道。SwiftPM 继续通过同一 Git 仓库的语义化标签消费。不得在 URL、包配置或提交文件中写入私有凭据。

# AGENTS.md

Compact instructions for OpenCode sessions working in `dwy-shared`.

## 基础库单包发布（强制）

- EUI 新增模块放入 foundations/web/eui/src，使用 @dwydev/eui 的独立子入口。只维护一个 package.json、版本、变更记录和发布工作流。根入口禁止引入业务模块或自动全量注册。各模块复用同一主题，业务按需导入，重模块延迟加载。每次发布回归全部模块、实际安装包及首屏 JS/CSS。
- Python 新增模块统一随 foundations/backend-py/pyproject.toml 的 dwyeapi 发布。可按职责分目录，通过 extras 声明可选依赖，未安装扩展时基础导入须可用。只维护一个发行版本、变更记录和 PyPI 发布流程，禁止为新模块另建发行包、标签或发布工作流。发布前回归基础安装及受影响扩展。
- 两端同步更新测试、示例、文档和对应 AppKit Skill。消费项目按需接入。

## Monorepo Layout

| Directory | Package Manager | Package | Type |
|-----------|-----------------|---------|------|
| `foundations/web/eui/` | pnpm | `@dwydev/eui` | Vue 3 component library (~95 components) |
| `foundations/web/playground/` | pnpm | — | Docs portal (Vite SPA) |
| `tools/dwy-cli/` | pnpm | `create-dwy` | CLI scaffold + Claude config sync |
| `foundations/backend-py/` | uv | `dwyeapi` | FastAPI infrastructure (Python 3.11+) |
| `foundations/backend-py/src/dwyeapi/device/` | uv | `dwyeapi[device]` | native device fingerprint package |
| `foundations/backend-py/src/dwyeapi/auth/` | uv | `dwyeapi[auth]` | Application authentication and independent administrator sessions |
| `foundations/backend-go/` | Go Modules | `foundations/backend-go` | Gin + GORM backend foundation (Go 1.27+) |
| `foundations/apple/` | SwiftPM (root `Package.swift`) | `AppleAppKit` | iOS/macOS frameworks, authentication, tests, and templates |

`pnpm-workspace.yaml` only covers `foundations/web/*` and `dwy-cli`. Python backend is managed separately by uv and **not** in the pnpm workspace.

自有库的源码目录统一使用 `e` 前缀。平台工作区目录、公开包名、模块名和导入入口保持各自的既有约定。

**Package manager**: use the pnpm version declared by root `package.json`; the workspace lockfile is `pnpm-lock.yaml`. Do not use yarn.

### 通用规则（语言无关）

- **Skill 命名（新增、改名和评审必检）**：本仓库所有 Skill 统一使用英文名称。目录名与 `SKILL.md` 的 `name` 必须一致，使用小写英文单词和连字符，可保留技术名称中的数字。Codex 列表直接使用 `name`，禁止另取展示名。新增 Skill 不配置 `agents/openai.yaml` 的 `interface.display_name`，已有该字段时必须与 `name` 完全一致。中文说明、触发场景和默认提示词保留中文。改名时同步更新调用、迁移映射和测试。

- **组件简洁性（所有平台，开发与评审必检）**：同一用途只保留一套清晰的公开接口。组件合并、改名或删除时，直接移除旧实现和入口，不为兼容旧版本保留别名、转发包装、废弃参数、旧路由或双轨逻辑。同步更新库内调用、测试、示例和文档，注明破坏性变更及迁移方式。接入项目由各项目组自行升级和适配。只有明确要求兼容时才保留必要逻辑，并注明移除条件。

- **自有封装命名（评审必检）**：本仓库新增的自有工具类和 UI 组件统一用大写 `E` 加 PascalCase 命名。`E` 代表 Easy，标识团队提供并维护的封装，例如工具类 `EFileDialog`、UI 组件 `EText`、`EPageTable`。直接使用的系统或第三方 API 沿用原名，避免仅为添加前缀创建包装层。本次基础库命名统一直接使用新名，仓内调用和文档同步更新。
- 导出的类、函数、组件 props 写清用途和调用约束。不看代码就看不出的约束要写。一行就能看懂的语句不写注释。
- 功能图标和状态图标必须使用 Lucide，禁止用其他图标库、平台符号或 emoji 替代。项目缺图先查 Lucide 官方库，官方库无准确匹配时，推荐相近的 Lucide 图标或自行绘制同风格 SVG，展示预览并经用户明确确认后再接入。
- 开发 iOS 和 Android 客户端时，默认按全面屏/刘海屏适配处理，优先基于安全区域和自适应布局而非固定边距。

正式代码与测试代码均禁止提交临时假实现、伪造成功、跳过鉴权或校验的调试旁路。提交前检查实际执行路径；移除临时代码时保留对应行为的验证。

## Developer Commands

### One-time setup

```bash
pnpm install                                          # frontend + CLI only
cd foundations/backend-py && uv venv && uv pip install -e ".[dev]"  # backend deps
```

### Build

```bash
pnpm build:eui         # @dwydev/eui (Vite, ES modules only)
pnpm build:frontend    # EUI 全部模块
```

### Dev

```bash
cd foundations/web/eui && pnpm dev      # vite build --watch (not a dev server)
cd foundations/web/playground && pnpm dev   # vite --host (docs portal, LAN accessible)
```

### Test

```bash
# eui — Vitest + jsdom
cd foundations/web/eui && pnpm vitest run
cd foundations/web/eui && pnpm vitest run tests/components/button.test.ts
cd foundations/web/eui && pnpm vitest run tests/utils/cn.test.ts

# ekit — Vitest + jsdom
cd foundations/web/eui && pnpm vitest run tests/kit

# eapi — pytest + pytest-asyncio (asyncio_mode = "auto")
cd foundations/backend-py && pytest tests/ -v
cd foundations/backend-py && pytest tests/test_security.py -v             # single module
```

### Lint

```bash
cd foundations/backend-py && ruff check src/ && ruff format --check src/  # ruff only; no frontend linter
```

### Public package release

Keep the Git source public and publish installable packages to public npm/PyPI through `.github/workflows/publish-*.yml` using OIDC. Each package tag is `<package-name>@<version>` and must match its manifest. The root workspace remains private; distributable npm packages use public access. Standard semantic Git tags remain the SwiftPM entry point and may create a GitHub snapshot. See `docs/private-distribution.md`.

## Architecture Quirks

### eui (@dwydev/eui)

所有自有 Vue UI 组件（基础控件、业务组件和页面组件）统一使用 `E` + PascalCase，文件名、公开组件名和模板标签一致。页面模板用 E 组件组合界面；已有组件能表达的结构、文字和交互直接复用。缺少能力时，在合适层级实现有明确用途的 E 组件，把语义 HTML、键盘交互和无障碍属性封装在组件内部。Vue 的 `template`、`slot`、路由出口等框架机制按原名使用。

- **Stack**: Vue 3 + Reka-ui primitives + Tailwind CSS 4 + vite-plugin-dts (`.d.ts` generation)
- **Build output**: ES modules only (`formats: ['es']`); externalized deps include `vue`, `reka-ui`, `@vueuse/core`, `lucide-vue-next`, `zod`, etc.
- **Path alias**: `@/` → `./src/`
- **Reka-ui binding rule**: always use `v-model` (`modelValue`/`update:modelValue`), never `:checked`/`@update:checked`
- **EConfigProvider is mandatory** at the app root. Without it, date pickers/calendars render in English, z-index is uncoordinated, and UI text falls back to defaults. See `references/eui-integration-guide.md` for full setup.
- **Known peer-dep issue**: `vue-sonner` may need manual install in consuming projects due to pnpm strict hoisting.

### ekit (@dwydev/eui/kit)

- **Thin wrapper policy**: do not reinvent wheels. Priority: 1) `@vueuse/core` re-export, 2) mature npm library thin wrapper, 3) custom implementation (with justification).
- **Type leakage rule**: never re-export underlying library types/classes from `src/index.ts`. Public API must use ekit-owned types (e.g., `HttpClient`, not `AxiosInstance`).
- **Request module**: factory + plugin chain (`tokenPlugin`, `unwrapPlugin`, `refreshTokenPlugin`). Unwrap expects `{ code, message, data, timestamp }`.

### eapi (dwyeapi)

- **Environment**: `BaseSettings.environment` defaults to `"prod"` (safe-by-default). Use `is_dev()` / `is_prod()` / `get_environment()`.
- **FastAPI docs**: only expose `/docs`, `/redoc`, `/openapi.json` when `is_dev()`.
- **Ruff config**: line length 120, rules `E,W,F,I,N,UP,B,SIM,RUF`.
- **Conftest quirk**: `foundations/backend-py/tests/conftest.py` has an `autouse` fixture that resets the global environment back to `"prod"` after every test to prevent state leakage.
- **Tasks module**: requires `[tasks]` extra (`arq`).

### CLI (create-dwy)

- No build step (`build:cli` is a no-op).
- 已实现入口必须出现在 `dwy --help`；禁止把可用命令藏成「隐藏命令」。
- Commands: `dwy` / `dwy sync`（范围 → Skills → 项目 Rules → 通用规范 → Hooks → CLI → 确认）；`dwy refresh`（无交互刷新共享库、全局和当前项目已有配置，以及其他已登记项目的 Skills 和 Hooks；`--workspace` 指定并记住工作区，`--current` 限定当前范围，`--dry-run` 只预览）；`dwy migrate`（迁移老项目入口）；`dwy upgrade`（更新到 npm 正式版 latest）；`dwy --help` / `dwy --version`。
- Skills / Rules 按分类显示 Tab；通用规范和 Hooks 默认启用，项目已有有效全局提供者时跳过对应选择且不重复写入。CLI 最后选择，Codex 默认选中，并恢复当前范围已同步的其他 CLI。Commands 停用并保留本地文件，启动时展示 dwy 品牌。
- 不存在 `dwy claude sync` / `dwy codex sync` / `dwy sync md` / `dwy skills install`（平台选择与刷新外部 skill 都在 `dwy` 交互里完成）。
- AI 模板目录为 `tools/dwy-cli/templates/ai-tools`；优先使用显式开发覆盖或本地来源，否则检查远端 `develop`，离线使用有效缓存或随包模板。模板内容变更不必单独发布 CLI。`dwy sync` 确认后修改目标配置和所选共享内容；`dwy refresh` 无交互更新共享内容及已有启用项，并清理模板已移除的受管 Skills，远端更新失败并回退时暂停清理。主动调整启用项使用 `dwy sync`。项目已被有效全局入口完整覆盖的 Skills 禁止重复勾选。详见 `docs/cli-sync.md`。

## Workflow Conventions

### Git commit scope (mandatory for single-package changes)

Scope enum: `eui` | `eapi` | `cli` | `playground`

```
feat(eui): add Image component
chore: upgrade Vite to 8.x      # cross-package, omit scope
```

### Base-library change process (eui / eapi)

1. **Update tests first** — add/modify cases before touching source
2. **Implement**
3. **Regression** — run scoped tests based on blast radius (single component → shared util → full package)
4. **Sync docs** — keep `TEST_CASES.md` aligned with actual tests

Never skip tests for base-library changes. Never let `TEST_CASES.md` drift from real test files.

### Documentation sync constraints

#### 基础库发布检查与全局刷新

- 修改和发布基础库时使用 `dwy-share-release`，按 [基础库发版检查](docs/release-skills.md) 接入本仓库映射。新检出安装 `scripts/pre-push`，保留已有 Git Hooks。Apple、Vue、React、Python 和 Flutter 基础包发版前按上个同包标签审查接入变化，在本版记录每个相关 Skill 的更新路径或无需更新的具体依据。
- 将实现、记录和模板提交到 develop 后，打标签前运行 `python3 scripts/check_release_skills.py '<拟发标签>'`。先单独推送 develop 并回读远端，再运行 `dwy refresh`，核对全局共享副本及已启用入口。仅修改 Skill 模板时也需在获授权推送后执行刷新。检查、推送或刷新失败不得继续发版。

#### AppleAppKit 版本与 Skill 同步（强制）

- iOS/macOS 共用的 AppleAppKit 默认发布 `MAJOR.MINOR.PATCH` 正式版本（如 `0.8.2`、`0.8.3`）；只有用户主动明确要求时才发布 beta、alpha、rc 等预发布版本。按变更兼容性递增版本，保留历史预发布标签和记录。
- AppleAppKit 每次变更版本、更新 `foundations/apple/CHANGELOG.md`、创建或发布新语义化 tag 前，必须以本次版本和上一发布 tag 的实际差异检查 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 及其引用资料是否需要更新；iOS、macOS 任一侧变化都适用。
- 检查公开产品/API、调用方式、初始化和生命周期、权限/配置、最低系统及工具链、废弃/迁移说明、示例和文档路径。消费规则受影响时，同步检查相应 `dwy-ios`、`dwy-macos`、`dwy-swift` 引用资料。
- 需要更新时，必须在打 tag 前提交对应 Skill 源文件和资料并记录实际更新路径。无需更新时按必检项分别写明依据，例如“Skill 同步检查：dwy-macos 无需更新，平台指南未引用该接口”。不为凑记录强改 Skill。
- 复用已存在 tag 时核对其代码与 Skill 检查记录，不重写标签。该检查不授权自动发布、推送或修改用户全局已安装 Skills。

When these docs change, sync to the dwy-cli template paths:

| Source | Target sync path |
|--------|------------------|
| `docs/eui-integration-guide.md` | `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/eui-integration-guide.md` |
| `docs/eui-design-guide.md` | `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/eui-design-guide.md` |
| `docs/eui-landing-design-guide.md` | `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/eui-landing-design-guide.md` |
| `docs/tasks-integration-guide.md` | `tools/dwy-cli/templates/ai-tools/skills/Python/dwy-python-appkit/references/eapi/tasks-integration-guide.md` |

Playground imports `docs/eui-integration-guide.md` via `?raw`; it does **not** need a separate copy.

## Entry Points

- **eui lib entry**: `foundations/web/eui/src/index.ts`
- **ekit lib entry**: `foundations/web/eui/src/kit/index.ts`
- **eapi lib entry**: `foundations/backend-py/src/dwyeapi/__init__.py`
- **eapi test root**: `foundations/backend-py/tests/conftest.py`
- **Playground entry**: `foundations/web/playground/src/main.ts`

## File Ownership

- Component source: `foundations/web/eui/src/components/{name}/EName.vue` + `types.ts` + `index.ts`
- eui test files: `foundations/web/eui/tests/components/{name}.test.ts` and `foundations/web/eui/tests/composables/`
- ekit test files: `foundations/web/eui/tests/kit/{module}/{module}.test.ts`
- eapi test files: `foundations/backend-py/tests/test_{module}.py`
- eui theme CSS: `foundations/web/eui/src/theme/` (tokens.css, dark.css, index.css)
- CLI templates: `tools/dwy-cli/templates/project/{template}/`
- Distributable AI skills: `tools/dwy-cli/templates/ai-tools/skills/`

## CLAUDE.md

See `CLAUDE.md` for full build/test/release details, design system references, and extended conventions. This `AGENTS.md` is the condensed quick-start; `CLAUDE.md` is the exhaustive source of truth.

## Flutter 开发

`foundations/flutter/` 工作区另遵循 `foundations/flutter/AGENTS.md`。团队 Skills 位于 `tools/dwy-cli/templates/ai-tools/skills/Flutter/`：Dart 代码使用 `dwy-dart`，分层与抽取使用 `dwy-flutter-architecture`，Widget 与平台使用 `dwy-flutter`，自有基础包使用 `dwy-flutter-appkit`。配合匹配的 Flutter/Dart 官方 Skill；本工作区工具链基线见 `foundations/flutter/docs/development-baseline.md`。使用官方 CLI 或已核实官方 MCP 验证，不能用静态文件检查代替运行结果。
