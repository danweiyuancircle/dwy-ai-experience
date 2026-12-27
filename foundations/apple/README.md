# Apple App Kit（iOS / macOS 应用骨架）

[组件迁移指南](Docs/MIGRATION.md) 涵盖5.0.0 组件命名、分段选择以及 4.0.0 下拉和设置行接口。使用已发布版本的项目升级前请先核对调用点。

新项目按平台分目录，iOS、macOS 内部均遵循**四层职责**。目录或 SPM 包增加不新增层级：

```
MyApp/
  ios/              # 单平台只生成所选端；双端同时生成 ios 与 macos
    App/            # ① App 装配
    Features/       # ② 功能页面
    BusinessUI/     # ② 业务定制 UI，编入 App
    project.yml
  macos/            # 与 ios 同职责；不编译另一端源码
  packages/MyAppCore/
    Package.swift
    Sources/ProdBiz/  # ③ UI 无关业务核心
    Tests/ProdBizTests/
  docs/ARCHITECTURE.md
  scripts/check-architecture.py
```

## 四层

| 层 | 目录 | 职责 |
|----|------|------|
| ① App | 本端 `App/` | 入口、DI、路由、scene/window 生命周期 |
| ② Features | 本端 `Features/`、`BusinessUI/`，按需产品 UI 包 | 页面、页面状态、业务定制 UI |
| ③ ProdBiz | 产品核心包、按需本端 `Platform/` | 业务模型、规则、协议、服务与平台业务适配 |
| ④ SharedKit | AppleAppKit 实际 products | 通用基础能力、基础 UI 与系统适配，不建空层锚点 |

规约：[Docs/ARCHITECTURE.md](Docs/ARCHITECTURE.md)

双端 UI 组件、独立示例与当前验收状态：[foundations/apple/Docs/UI_FOUNDATION_IMPLEMENTATION.md](Docs/UI_FOUNDATION_IMPLEMENTATION.md)。规范与 tokens 入口：[foundations/apple/Docs/UI_FOUNDATION_PLAN.md](Docs/UI_FOUNDATION_PLAN.md)。

## Playground

- iOS [组件演示](packages/iOS/eplayground/Hosts/IOSControls/README.md) · [邮箱认证](packages/iOS/eplayground/Hosts/EmailPasswordAuth/README.md)
- macOS [组件演示](packages/macOS/eplayground/Hosts/MacControls/README.md) · [业务演示](packages/macOS/eplayground/Hosts/MacBusiness/Sources/MacBusinessGallery) · [Google 登录](packages/macOS/eplayground/Hosts/MacGoogleAuth/README.md)
- 双端共享 [动效](packages/Shared/eplayground/Hosts/Motion/README.md) · [权限](packages/Shared/eplayground/Hosts/Permissions/README.md) · [离线同步](packages/Shared/eplayground/Hosts/OfflineSync/README.md)

两端分别通过 `EIOSPlayground` 和 `EMacPlayground` 展示组件及接入指南。

## 部署

权限模块接入、按需产品与宿主配置见 [foundations/apple/Docs/Permissions.md](Docs/Permissions.md)，源码纳管审查见 [foundations/apple/Docs/Permissions-Upstream-Audit.md](Docs/Permissions-Upstream-Audit.md)，双端宿主示例见 [foundations/apple/packages/Shared/eplayground/Hosts/Permissions/README.md](packages/Shared/eplayground/Hosts/Permissions/README.md)。

| 平台 | 最低版本 |
|------|----------|
| iOS | **26.0+** |
| macOS | **26.0+**（Apple Silicon arm64） |

统一最低支持与逐版本适配、SDK 编译 / 自动化 / 实际交互边界见 [foundations/apple/Docs/PLATFORM_COMPATIBILITY.md](Docs/PLATFORM_COMPATIBILITY.md)；适配系统 27 不表示提高最低版本或全量验收通过。

## 新项目接入

使用 `dwy-apple-architecture` 确定平台和业务核心边界，按 `dwy-ios` 或 `dwy-macos` 建立目标，再用 `dwy-apple-appkit` 接入已发布的 SwiftPM 版本。共享业务核心依赖 `ESharedKit`，各端应用链接本端 Kit。追加平台时保留已有业务核心和依赖锁。

## 全局控件主题（当前源码）

在每个独立窗口或场景的根视图注入一次 `.eControlTheme(theme)`。使用 macOS `.eBusinessPreferences` 时将同一份基准主题传入其 `theme:` 参数，让用户的字号和密度偏好继续生效。

```swift
var theme = EControlTheme.standard
theme.size.action = 48
theme.spacing.controlGroup = 10
```

| 配置 | macOS | iOS |
| --- | --- | --- |
| 内容区标准高度 | `size.action` 默认 36 pt，紧凑和宽松档分别减、加 4 pt | `size.action` 默认 44 pt，触点至少 44 pt |
| 输入、搜索单独覆盖 | `fieldHeight`、`searchHeight` | `size.field`、`size.search` |
| 控件、卡片圆角 | `fieldRadius`、`cardRadius` | `radius.field`、`radius.card` |

按钮、图文菜单、普通输入框和搜索框默认继承标准高度。Mac 普通输入框默认从 30 pt 升至 36 pt，需保留原尺寸时设置 `theme.fieldHeight = 30`。单独指定后，该类控件不再跟随标准高度。Mac 之前借用输入框高度的页内工具按钮、设置行、侧栏项和购买卡片现改为跟随操作高度。Mac 的 `actionHeight` 为当前密度下的实际值，设置时会反算基准高度。

内容区菜单式选择器遵守最小布局高度。原生底板、工具栏和弹出菜单项仍由系统绘制。Mac Tab 比标准操作低 4 pt。新增控件优先复用对应的主题值，在默认与自定义主题下验证尺寸联动。

### 颜色继承

主题通过 SwiftUI 环境传递。内容标题、说明、图标、背景、分隔线和状态提示读取对应的语义色。在根视图设置主题即可，避免用根级 `.foregroundStyle` 覆盖原生按钮、链接和选中项。

| 用途 | macOS | iOS |
| --- | --- | --- |
| 强调色与前景 | `accent`、`colors.onAccent` | `accent` 的四组 `EAccentColors`，按外观和对比度解析 |
| 正文和说明 | `colors.text`、`colors.secondaryText` | `colors.primary`、`colors.secondary` |
| 内容背景、卡片、分隔线 | `colors.background`、`colors.surface`、`colors.separator` | 同 macOS |
| 成功、警告、危险 | `colors.success`、`colors.warning`、`colors.danger` | 同 macOS |
| 浮层效果 | `colors.shadow` 控制自绘阴影 | `colors.scrim` 控制任务遮罩 |

普通反馈渠道使用强调色与对应的前景色。第三方渠道标识、Apple 登录、系统焦点反馈和原生材质保留自己的配色。新增自绘颜色时先复用主题中的语义色，新增颜色需同步 Playground 色板及明暗、高对比度测试。

## 骨架仓（④ 实现）

```
foundations/apple/packages/Shared/       eshared-kit（ESharedKit） esync（ESync） eplayground（共享示例）
foundations/apple/packages/iOS/          ekit eplayground PermissionsKit
foundations/apple/packages/macOS/        ekit eplayground PermissionFlow
foundations/apple/Tests/               通用模块、认证与架构回归
foundations/apple/scripts/             本地双端验证
```

所有 iOS/macOS 实现与配套文件统一在 `foundations/apple/`；认证代码不再分散在 `modules/auth/`。仓库根 `Package.swift` / `Package.resolved` 保留为远程 SwiftPM 的包入口与依赖锁文件，所有 target 均指向 `foundations/apple/`。产品划分见下方“产品”一节。

iOS 与 macOS 分别维护设计规范及平台组件，双端抽取方案见 [foundations/apple/Docs/DESIGN_SYSTEMS.md](Docs/DESIGN_SYSTEMS.md)、[foundations/apple/Docs/IOS_DESIGN_SYSTEM.md](Docs/IOS_DESIGN_SYSTEM.md) 和 [foundations/apple/Docs/MACOS_DESIGN_SYSTEM.md](Docs/MACOS_DESIGN_SYSTEM.md)。根清单支持 iOS 26+。

专业 UI 基础库的完整范围见 [foundations/apple/Docs/UI_FOUNDATION_PLAN.md](Docs/UI_FOUNDATION_PLAN.md)，包含 [全局设计 tokens](Docs/DESIGN_TOKENS.md)、[配置与使用规则](Docs/DESIGN_CONFIGURATION.md)、通用组合、可选业务组件及新项目接入验收；这些方案内容尚未全部实现或发布。

第二版方案已补齐 Skill 对照细则和 [首批组件规格](Docs/COMPONENT_SPECIFICATIONS.md)，默认值、状态与事件可作为实施基线。文档复审不代替组件实现、目标系统或消费工程验收。

macOS 26 控件位于 `EMacKit`，包括按钮、菜单、选择、输入与表单。接入及限制见 [foundations/apple/Docs/MAC_CONTROLS.md](Docs/MAC_CONTROLS.md)，独立展示源代码位于 `foundations/apple/packages/macOS/eplayground/Hosts/MacControls/`。原型未发布、ADBox 尚未迁移；窗口边缘下拉、完整辅助功能和 macOS 26 实机验收仍是发布门槛。

`EMacKit` 在共享控件上提供可组合的设置、购买、帮助、导出、快捷键、评分、账号与同步 UI。使用 `swift run MacBusinessGallery` 查看接入示例。详见 [macOS 业务 UI 接入指南](Docs/Mac-Business-Kit.md)。

邮箱密码登录注册组件在 `EIosKit`（会话与状态机在 `ESharedKit`）。接入说明见 `foundations/apple/Docs/EMAIL_PASSWORD_AUTH.md`，可运行示例见 `foundations/apple/packages/iOS/eplayground/Hosts/EmailPasswordAuth/`。

原生 Apple 登录在 `ESharedKit`，两端共用。Google 登录的配置和令牌处理在 `ESharedKit`，呈现入口在 `EIosKit` 和 `EMacKit` 的 Core。官方按钮、宿主窗口与会话取消说明见 `foundations/apple/Docs/APPLE_AUTH.md`。

## 产品（2.0.0）

| 产品 | 内容 | 谁链接 |
| --- | --- | --- |
| `ESharedKit` | 基础类型、日志、本地化、缓存、购买、认证核心、Apple 登录、Google 登录共享逻辑（依赖 GoogleSignIn SDK）、权限状态、`ESharedFile`、`EActionTask` | 两端共享的纯逻辑包 |
| `EMacKit` / `EIosKit` | 系统能力、权限说明、本端基础与业务组件，再导出 `ESharedKit` | App 与 Features，一行 import |
| `ESync` | GRDB 离线同步 | 可选 |
| `EIOSPermission` | iOS 权限统一入口 `EPermissions`，含通知和设置跳转 | 使用权限时链接，核对归档中的用途声明与授权能力 |
| `EMacPlayground` / `EIOSPlayground` | 组件展示 | 开发工具 |

升级步骤见 [2.0.0 迁移指南](Docs/MIGRATION.md)。

远程：https://github.com/danweiyuancircle/dwy-ai-experience.git

业务 App 对**跨仓库基础库只用已发布精确版本**，禁止引用本机源码路径；本产品内部包使用相对 path：

```swift
.package(url: "https://github.com/danweiyuancircle/dwy-ai-experience.git", exact: "2.0.0")
// product 的 package 名是仓库名 dwy-ai-experience
```

每个产品用自己的 `Package.resolved` 钉死 revision。**已上线的 App 默认不升级。**

要不要 bump，只看 [CHANGELOG.md](CHANGELOG.md) 里该版本的 **兼容性** 表（破坏面、不升少什么、要不要改 App）。不要靠读 diff。

改骨架：改本仓 → 先写 CHANGELOG 兼容性四行 → 打 **同号 tag** → 各 App 自己决定是否 bump。0.x 升 minor 视为可破坏。外部基础库不用 `branch: main` 或 `.package(path:)`；各直接消费者的声明与已有锁文件须一致，不为减少声明增加转发层。

业务仓禁止再复制 `ESharedKit` 的日志、本地化与基础能力。本地模块名不要以 `E` + 平台/Shared 前缀命名，避免与基础库冲突。

## 版本与发版

活文档：[CHANGELOG.md](CHANGELOG.md)。每一节必须写：相对上一版能否不改 App 继续编、不升会少什么、升上来可选/必改项、最低系统。缺一节不准打 tag。

按 [基础库发版检查](../../docs/release-skills.md) 完成本机双端验证、Skill 同步与提交。检查拟发标签，推送并回读 develop，执行 `dwy refresh` 并核对全局副本，再推送正式标签。消费项目独立决定升级时间。

## 自测

```bash
bash foundations/apple/scripts/verify-macos.sh
bash foundations/apple/scripts/verify-ios.sh
```
