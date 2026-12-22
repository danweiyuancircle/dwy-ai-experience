# iOS/macOS 框架维护入口

AppleAppKit 已合入开发套件仓库 `dwy-shared`，统一 Git 来源为 `https://github.com/danweiyuancircle/dwy-ai-experience.git`。后续修改在本仓 `foundations/apple/` 内进行，不再维护独立 `ios-arc` 工作树。

## 从 0.45.0 升级到 1.0.0

macOS 的 EImage 和 EMenuBarExtra 使用平台组件。需要 SwiftUI 原生类型时直接使用 SwiftUI.Image 和 SwiftUI.MenuBarExtra。

在 SwiftPM 清单、Xcode 目标和工程生成配置中同时替换产品，删除重复依赖，再调整 import 与模块限定名。一个平台应用只需导入本端 Kit。共享业务模块只导入所需逻辑，不导入平台 Kit。

| 旧入口 | 1.0.0 |
| --- | --- |
| ESharedCore | ESharedKit |
| EIOSCore、EIOSUI | EIosKit |
| EMacCore、EMacUI | EMacKit |
| EDesignCore | 移除导入，使用本端 Kit 的类型 |
| EIOSPermissions、EMacPermissions | EPermissions，保留各端原有调用方式 |
| IOSPermissionError、MacPermissionError | EPermissionError |
| MacPermission、EMacGlobalHotkey | EPermission、EGlobalHotkey |
| BusinessShortcut、BusinessShortcutAction、BusinessShortcutError | EBusinessShortcut、EBusinessShortcutAction、EBusinessShortcutError |
| LocationPermissionSnapshot、LocationPermissionError | ELocationPermissionSnapshot、ELocationPermissionError |
| CalendarPermissionAccess、HealthPermissionError | ECalendarPermissionAccess、EHealthPermissionError |

不保留旧入口。同步、Google 登录和 iOS 隐私权限按需显式链接相应产品。更新版本锁后分别编译目标，核对权限说明、设置返回、主题及系统交互。不要因模块改名清空用户设置。

## 当前目录

- `foundations/apple/Sources/Shared/`：跨平台基础能力与 ESharedKit。
- `foundations/apple/Sources/iOS/ekit/`：iOS 系统能力和界面。
- `foundations/apple/Sources/macOS/ekit/`：macOS 系统能力和界面。
- `foundations/apple/Sources/Integrations/esocial-signin-google/`：可选 Google 登录适配器。
- `foundations/apple/Tests/`：框架、认证与模板生成测试。
- `foundations/apple/Templates/`、`foundations/apple/scripts/`、`foundations/apple/Docs/`：模板、生成器和接入文档。

仓库根 `Package.swift` 保留为远程 SwiftPM 入口，`Package.resolved` 记录开发依赖版本。部署底线为 iOS 26 和 macOS 26（Apple Silicon）。

## 历史版本

历史标签保持原内容。业务应用继续使用原有固定版本，后续升级由各应用单独决定。

来源清单和初次迁移哈希保存在 `docs/archive/migration-reports/apple-sources.json`，历史验证记录见 `docs/archive/migration-reports/apple.md`。其中 `foundations/apple/`、`modules/auth/foundations/apple/` 均为初次迁移的历史路径。

旧目录中的未提交认证源码与测试已承接到本仓；Google SDK 适配器保留统一仓库现有的 9.1.0 和 Swift 并发兼容实现。应用账户、业务数据库和登录配置仍由各宿主独立维护。

## 复现验证

从统一仓库根运行：

```bash
swift package dump-package
python3 -m unittest discover -s foundations/apple/Tests -p 'test_*.py'
swift test --force-resolved-versions
ios_sdk_path="$(xcrun --sdk iphonesimulator --show-sdk-path)"
swift build --force-resolved-versions --triple arm64-apple-ios17.0-simulator --sdk "$ios_sdk_path"
```

框架单测和 SDK 编译不包含业务应用接入及真实 Google OAuth 验收。

## 本次本地验证（2026-10-21）

| 检查 | 结果 |
| --- | --- |
| 原统一仓库文件迁移 | 92 个文件均在新位置，未遗漏；另承接旧框架迁移说明。 |
| SwiftPM 包清单 | 10 个 product、16 个 target，所有 target 路径均位于 `foundations/apple/`。 |
| 完整 Swift 单测 | 43 项通过、0 失败，其中 ESharedKitTests 18 项。 |
| 真实模板生成 | iOS、macOS、仓库根覆盖参数共 3 项通过。 |
| iOS 全产品编译 | 使用真实 iPhoneSimulator SDK 与 `arm64-apple-ios17.0-simulator`，exit 0。 |
| 依赖锁定 | `Package.resolved` 未改动；复验使用 `--force-resolved-versions`。 |
| 旧目录依赖 | RightFlow、Quadrant、ADBox 的包配置没有指向旧目录的本地依赖；新构建缓存不借用旧目录对象。 |

全产品模拟器编译发现并修复 macOS 主题监听缺少平台判断的问题。发布前在本机执行 `foundations/apple/scripts/verify-ios.sh`，覆盖该回归。

初次网络拉取超时后，复验以 `--skip-update` 使用本地完整 Git 缓存；缓存中的锁定源码已独立复制，未修改依赖版本。本节为本地验证结果，不代表远端 CI 或新版本发布。
