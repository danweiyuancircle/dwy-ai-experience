# EIOSPlayground

`EIosKit` 的可选组件目录，仅用于开发和验收，不要在正式 App 链接。最低 iOS 26。

结构与 `EMacPlayground` 相近：目录（搜索 + 分类）、组件详情（符号、模块、最低系统、实时预览、示例状态切换与重置、支持的能力、用法与约束、可复制 Swift 示例）、主题与设计令牌页。`NavigationSplitView` 在 iPhone 折叠为单栏，iPad 宽屏为双栏，首次进入显示主题预览。

## 使用

```swift
import EIOSPlayground

WindowGroup { EIOSPlayground() }
```

`IOSPlayground` 自带 `NavigationSplitView`，不要嵌入另一个 `NavigationStack`。预览设置（外观、语言、大字号、备用品牌色、浮动材质）只作用于预览子树，不写 `EThemeManager` 或用户偏好。可运行入口见 `foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/README.md` 的 `IOSPlayground` scheme。

## 统一目录

在「设计基础 → 主题与设计令牌 → 卡片与列表」切换同一批资料的自适应卡片和分组列表。点击星标再切换布局，收藏应保留。辅助字号下卡片单列显示。「应用场景 → 资料库样板」使用同一个预览，支持搜索和仅看收藏。各入口状态独立，不写入用户数据。

设计基础包含令牌、动效和离线集成指南。应用场景包含资料筛选与收藏、本地邮箱格式检查与主题选择、通知权限、示例缓存与字节格式化。通知只在主动点申请时请求，示例缓存独立于宿主。指南收录认证、权限、同步等需要业务配置的接入资料。

在仓库根目录运行 `node foundations/apple/packages/macOS/eplayground/Scripts/sync-guides.mjs --ios` 更新 iOS 离线指南，追加 `--check` 验证。两端共用生成脚本，各自打包资源。

## 与 macOS 版的关系

macOS 版全部位于 `#if os(macOS)` 并绑定 AppKit，无法复用；本目录独立实现。目录、文档、搜索、预览选项为平台无关代码（`IOSPlaygroundComponent.swift`、`IOSPlaygroundDocumentation.swift`、`EIOSPlaygroundCatalog.swift`），macOS 上 `swift test --filter EIOSPlaygroundTests` 可执行；视图与 fixture 位于 `#if os(iOS)`。

## 新增组件

1. 在 `IOSPlaygroundComponent` 增加 case、分类与场景，在 `IOSPlaygroundDocumentation.swift` 补中英文说明。
2. 在 `Fixtures/` 新增 `<Name>Example.swift`，并在 `EIOSPlaygroundFixture.swift` 的 switch 映射（漏写会编译失败）。
3. 运行 `python3 -I foundations/apple/packages/iOS/eplayground/Scripts/sync-examples.py` 生成 `Resources/Examples/*.swift.txt`；`--check` 只检查不写入。
4. 目录覆盖测试会对比公开 iOS E* 视图与目录符号，缺项直接失败。
