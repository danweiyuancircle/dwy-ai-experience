# 仓库目录布局

仓库按平台、包类型和工具职责划分。一级目录保持稳定，新增能力优先放入对应工作区，不为单个功能增加新的顶层目录。

```text
dwy-shared/
├── foundations/
│   ├── apple/              # iOS/macOS Swift 基础库、示例、模板和 Playground
│   ├── flutter/            # Flutter 基础包、示例和 Playground
│   ├── web/                # Vue 组件库和文档站
│   └── backend/            # Python/FastAPI 基础库、扩展包和测试
├── tools/
│   └── dwy-cli/            # CLI、项目脚手架和 AI 配置分发
├── docs/                   # 跨平台接入、架构和发布文档
├── ci/                     # 跨包验证环境
├── scripts/                # 跨包维护与验证脚本
└── assets/                # 跨平台共享资源
```

## 平台工作区

### Apple

根目录 `Package.swift` 是 SwiftPM 远程入口。源码和测试位于 `foundations/apple/`。

- `foundations/apple/Sources/Shared/`：iOS 与 macOS 共用实现
- `foundations/apple/Sources/iOS/`：iOS 实现与 `EIOSPlayground`
- `foundations/apple/Sources/macOS/`：macOS 实现与 `EMacPlayground`
- `foundations/apple/playground/`：Playground 统一说明入口
- `foundations/apple/Examples/`：可运行示例工程

### Flutter

- `foundations/flutter/packages/`：可复用 Flutter 包
- `foundations/flutter/examples/`：示例应用
- `foundations/flutter/playground/`：Playground 统一说明入口
- `foundations/flutter/docs/`：Flutter 专属文档

当前 Flutter 组件演示应用是 `foundations/flutter/examples/component_gallery`。它使用 `foundations/flutter/packages/edesign` 提供的 Playground 能力，生产入口不导入演示代码。

### Web

- `foundations/web/eui/`：Vue 组件库 `@dwydev/eui`
- `foundations/web/playground/`：Vue 文档与演示站

React 组件库和演示站已归档至 `backups/eui-react/` 和 `backups/playground-react/`，不参与 pnpm 工作区。发布工作流保存在 `backups/publish-eui-react.yml`。恢复开发时需还原目录、发布检查映射和工作流，并更新锁文件。

### Backend

- `foundations/backend-py/src/dwyeapi/`：`dwyeapi` Python FastAPI 主包
- `foundations/backend-py/packages/`：Python 后端可选扩展包
- `foundations/backend-py/tests/`：Python 后端测试
- `foundations/backend-go/eapi/`：Go + Gin 后端基础库子包
- `foundations/backend-go/cmd/example/`：Go 后端示例服务与集成测试

### CLI 与 Skills

`tools/dwy-cli/` 是 CLI 和模板的单一发布边界。

- `tools/dwy-cli/src/`：CLI 实现
- `tools/dwy-cli/templates/project/`：项目脚手架模板
- `tools/dwy-cli/templates/ai-tools/skills/`：Skills 源模板
- `tools/dwy-cli/templates/ai-tools/hooks/`：Hook 源模板

Skills 不在根目录重复维护。CLI 发布包携带 `templates/`，用户通过 `dwy`、`dwy refresh` 和 `dwy migrate` 管理项目与全局副本。

## 入口与发布

| 工作区 | 包管理器 | 主要入口 |
| --- | --- | --- |
| Apple | SwiftPM | 根 `Package.swift` |
| Flutter | Dart/Flutter | `foundations/flutter/pubspec.yaml` 与各 package 的 `pubspec.yaml` |
| Web | pnpm | 根 `pnpm-workspace.yaml` |
| Backend (Python) | uv | `foundations/backend-py/pyproject.toml` |
| Backend (Go) | Go Modules | `foundations/backend-go/go.mod` |
| CLI | pnpm/npm | `tools/dwy-cli/package.json` |

生成物和缓存不属于源码布局。`.build/`、`build/`、`dist/`、`.pytest_cache/`、`.ruff_cache/` 和 `.swiftpm/` 不应作为新的业务目录使用。
