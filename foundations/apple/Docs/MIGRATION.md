# iOS/macOS 框架维护入口

## 5.0.0 组件统一

双端源码移除下列旧接口。锁定 4.x 的项目继续使用对应标签的 API。升级时同时迁移业务、测试与示例，已有设置绑定和持久化键保持不变。

| 旧接口 | 新接口 |
| --- | --- |
| EStatusBadge | 改为 ETag，默认纯文字。需要保留原图标时使用 `ETag(title, tone: tone, icon: tone.symbolName)`。EStatusTone 新增 .primary，穷举 switch 须补分支。 |
| .eToolbarBadge(count) | 改为 `EBadge(count: count) { label }`，数字悬浮在单个图标右上角。工具栏使用 .toolbar（macOS）或 .navigation（iOS）预留空间。 |
| EChoicePicker、EChoicePresentation | 分段改用 ESegmented，删除 presentation 参数，保留稳定的 .tag。标签上的 .disabled(flag) 改为 .eSegmentDisabled(flag)，整组仍用 .disabled(flag)。移除 radioGroup 和 inline。希望使用下拉时改用 EDropdown 和 EDropdownOption，设置行使用 ESettingsRow.picker。 |
| EInputView、ETextField、ETextFieldType | 两种输入框统一用 EInput，输入类型用 EInputType。macOS 行内搜索继续用 ESearchField。 |
| EProgressView | EProgress。macOS 的遮罩修饰符仍为 .eProgressView。 |
| EShareLink、ETabBar | EShareButton、ETabs。标签仍由宿主管理绑定或增删请求。 |
| EImage(systemName:)、EIcon(systemName:) | 双端功能图标改用 EIcon("refresh-cw")。图片使用 EImage。需要原生 Image 的参数使用 Image(lucide: "refresh-cw")。按钮等组件的 systemImage 参数保持不变。 |

分段选择示例使用业务提供的 `@Binding var mode: Int`。每项必须有稳定、唯一且与绑定类型一致的标签。

```swift
ESegmented("显示范围", selection: $mode) {
    Text("最近").tag(0)
    Text("全部").tag(1)
}
```

macOS 默认高 36 pt，iOS 使用胶囊外观，点击高度至少 44 pt。选中背景滑动由组件处理，业务不叠加动画或另绘背景。复核外部绑定变化、长文案、键盘操作和辅助功能标签。

## 统一下拉与设置行（4.0.0）

本次移除重复入口。3.x 项目先保留原有锁定版本，升级时一并迁移业务代码、测试和 Playground。

| 原调用 | 新入口 |
| --- | --- |
| EMenu / EMenuItem | EDropdown / EAction。支持自定义触发标签、分组、嵌套和危险操作。 |
| EPicker 的菜单模式，包括 selectedLabel | EDropdown，使用 options 中的选项标题。收起时仅测量选中内容。 |
| EPicker 的非菜单模式 | EChoicePicker，显式指定 presentation，原生选项保留 tag。 |
| iOS EThemePickerView / ELanguagePickerView | ESettingsRow.picker。外观绑定原有 mode，候选来自 ThemeMode.allCases。语言绑定 ELocalizationManager.shared.language，候选来自 supportedLanguages，使用 displayName。 |
| EBusinessSettingsGroup | ESettingsGroup，条件行和分隔线由组管理。 |
| ESettingsRow 初始化器 | 使用 picker、toggle、value、navigation、action、destructive、input 或 slider。替换尾部控件或整行时使用 custom。 |

两端均可在视图中这样使用。示例用 AppStorage 记忆单选，已有设置存储的应用直接传入其绑定。动态选项使用唯一稳定的值，缺项时不重写绑定。图标使用 Lucide 名称。

```swift
struct PreferencesExample: View {
    @AppStorage("appearance") private var mode = "auto"
    @State private var filters: Set<String> = []
    private let options = [EDropdownOption("auto", "自动"), .init("light", "浅色"), .init("dark", "深色")]

    var body: some View {
        VStack {
            ESettingsGroup {
                ESettingsRow.picker("外观", systemImage: "contrast", selection: $mode, options: options)
                ESettingsRow.custom("预览") { Text(verbatim: mode) }
                ESettingsRow.custom { Text("更改立即保存") }
            }
            EDropdown("筛选", selection: $filters, options: options)
            EDropdown("操作") {
                EAction("清除筛选", systemImage: "trash", role: .destructive) { filters.removeAll() }
            }
        }
    }
}
```

## 功能图标迁移（3.x）

这是一次破坏性变更。升级到包含 Lucide 的版本时，`systemImage`、`systemName` 等字符串参数仍可编译，但只接受共享目录里的 Lucide 名称。逐项检查按钮、菜单、设置、提示、标签页、枚举与远端配置。原有 SF 名称例如 `arrow.clockwise` 改为 `refresh-cw`，`gearshape` 改为 `settings`。原生功能图标改用 `Image(lucide:)` 或 `Label(_:lucide:)`。详见[图标使用与补充方式](DESIGN_CONFIGURATION.md#内容区的图标与操作)。

## 从 1.0.0 升级到 2.0.0

在 SwiftPM、Xcode 和工程生成配置中将 AppleAppKit 精确版本更新到 `2.0.0`。从 0.45.0 直接升级时，同时应用下方 1.0.0 的模块与类型映射。最低系统仍为 iOS 26、macOS 26（Apple Silicon）。

### 必须迁移的入口

- iOS 删除 15 个单项权限产品。移除对应依赖和 import，统一链接并导入 `EIOSPermission`。通知、设置跳转也从 `EIosKit` 移入该模块。继续用 `EPermissions.camera.request()` 等入口。
- 将 `ELocationPermission()` 替换为共享的 `EPermissions.location`，通过 `snapshot` 读取范围和精度。离开页面取消等待，从设置返回后重新查询。合并权限产品后，按[权限指南](Permissions.md)核对归档中的敏感 API、用途声明和能力配置。
- Google 登录移除 `ESocialSignInGoogle` 产品依赖及导入，改用 `EIosKit` 或 `EMacKit`。`EGooglePresentationAnchor` 改用 `UIViewController` 或 `NSWindow`。`EGoogleSignInProvider(configuration:presentationAnchor:)` 调用不变。`ESharedKit` 现会引入 GoogleSignIn SDK，宿主保留原有 URL scheme 和回调转交。
- 依赖源码路径的脚本将 `foundations/apple/Sources/` 改为 `foundations/apple/packages/`。原示例移入各平台和共享目录下的 `eplayground/Hosts/`，见 [Playground](../README.md#playground)。项目生成脚本已移除，按 `dwy-apple-architecture`、平台 Skill 和 `dwy-apple-appkit` 接入。

### macOS 可选调整

- 原生设置窗口可省略 `EBusinessSettingsPanel(standard:title:onClose:)` 的 `onClose`，使用系统关闭按钮。现有 sheet 仍可传入关闭动作。
- `eToolbarBadge(_:)` 的最小宽高由 15 pt 调整为 16 pt。调用方式、工具栏和按钮尺寸约束不变。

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

不保留旧入口。同步和 iOS 隐私权限按需显式链接相应产品。更新版本锁后分别编译目标，核对权限说明、设置返回、主题及系统交互。不要因模块改名清空用户设置。

## 当前目录

- `foundations/apple/packages/Shared/`：跨平台基础能力与 ESharedKit。
- `foundations/apple/packages/iOS/ekit/`：iOS 系统能力和界面。
- `foundations/apple/packages/macOS/ekit/`：macOS 系统能力和界面。
- `foundations/apple/Tests/`：框架、认证与架构测试。
- `foundations/apple/scripts/` 和 `foundations/apple/Docs/` 提供验证脚本与接入文档。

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
