# macOS 共享页面组合

页面使用 `EMacUI` 的通用 UI 入口。基础库内部可使用系统原生控件，系统版本适配、通用字号、间距、圆角与交互外观集中在基础库完成。

在设置页用 `EBusinessSettingsGroup` 包住同组设置行，整组沿用系统 `GroupBox` 的圆角和背景。原生分组表单用 `EForm(style: .grouped)` 配合 `Section`。普通表单为系统焦点环保留滚动边距。macOS 将 `ETextField` 改名为 `EInputView`。原 `type: .search` 改用 `ESearchField`，导航搜索使用 `.searchable`，筛选逻辑由宿主管理。明文与密码有内容时显示清空按钮，传 `showsClearButton: false` 隐藏。

状态图标和文字统一调用 `tone.color(theme.colors)`。浅色和深色默认值分别为普通灰 `#6B6B74 / #8E8E96`、成功绿 `#047857 / #4ADE80`、警告琥珀色 `#946000 / #FBBF24`、危险红 `#B91C1C / #FB7185`。增强对比度另由主题解析。自定义图标不改变状态。显式传 `.neutral` 的文字改用普通状态灰，想保留正文颜色时省略 tone。

| 入口 | 用途与边界 |
| --- | --- |
| `EPageHeader` | 设置和工具页的标题、副标题，读取主题字体并支持长文案 |
| `ESettingsPage` | 页内滚动、留白和可读宽度；不保存导航或业务状态 |
| `EItemRow` | 多操作行的悬停/选中背景与密度；内容槽不合并内部焦点 |
| `ESidebarItem` | 侧栏项字号与密度；选中和键盘导航仍由原生 List 管理 |
| `EManagementListStyle` | 管理列表的紧凑控件密度与原生列表样式 |
| `EReorderableList` | 拖拽和辅助功能等效排序；宿主提供稳定 ID 和持久化回调 |
| `EApplicationIcon` | 从本机 Launch Services 或显式路径读取原色 Logo，缺失时使用指定 SF Symbol |
| `EProgressView` | 行内等待、任务进度、说明和动作区布局；取消不会伪装为任务已经结束 |
| `EStateView` | 加载/空态/失败组合；`systemImage` 只指定展示图标，状态与动作由业务提供 |
| `EText`、`.eText(_:tone:)` | 文本语义角色（`body`、`secondary`、`caption`、`title`、`sectionTitle`、`pageTitle`、`monospaced`）。字体读 `ETypography`，颜色读 `ESemanticColors`，`tone` 复用 `EStatusTone` 表达成功/警告/失败色，状态仍须配有文字。修饰符可用于 `Text`、`Label` 等任意视图，业务页面不再裸写 `.font(.caption)`、`.foregroundStyle(.secondary)` |

### 破坏性变更与迁移

移除始终指向标准值的四个静态入口。视图声明 `@Environment(\.eControlTheme) private var theme`，从当前环境读值。非视图代码由调用方传入需要的主题值。

| 旧入口 | 迁移目标 |
| --- | --- |
| `EPalette.label / secondaryLabel / tertiaryLabel` | `theme.colors.text / secondaryText / tertiaryText` |
| `EPalette.accent / danger / sidebarShade` | `theme.accent`、`theme.colors.danger`、`theme.colors.sidebarSurface` |
| `ETypeScale.rowTitle / detail / meta / monoBody` | `theme.typography.body / secondary / caption / monospaced`，局部强调使用字体字重 |
| `ESpace.row / s / section / page` | `theme.spacing.group / fieldLabel / section / pageInset` |
| `ERadius.control / card` | 自定义内容外框用 `theme.fieldRadius / cardRadius`，原生控件保留系统形状 |

升级前检查应用自己的类型别名、字号枚举和云端存储。旧的 `.extraLarge` 与新的 `.small` 含义不同，不能直接强制转换。应用需要保留旧字号时，可将旧偏好映射为明确的 `ETypography(bodySize:)`，不可直接改写同步数据。

`EControlTheme.standard` 在普通浅色下使用冷白主题，主区和卡片为白色，侧栏为浅冷灰，不透明强调底使用 #076BE3 配白字。普通深色保留系统蓝和 AppKit 动态颜色。`colors.background` 用于内容页，`surface` 用于卡片与输入，`elevatedSurface` 用于 Toast 等浮层。配色跟随明暗外观，在增加对比度时提升强调色、辅助文字、状态文字和分隔线的对比度。原生窗口材质、选中态与键盘焦点继续由系统控件处理。

标准字号使用系统语义字体，AppKit 编辑器从 `NSFont.preferredFont(forTextStyle: .body)` 获取字号。应用可从 `.standard` 出发，使用 `ETypography(bodySize:)` 同步调整 SwiftUI 内容字体与 AppKit 编辑器字号，也可修改间距、圆角或个别颜色。替换不透明 `accent` 时按亮度推导黑白 `onAccent`，需要自定义前景时再覆盖 `colors.onAccent`，验证浅色、深色与增加对比度下的组合。普通悬停默认采用中性底色，可通过 colors.hover 单独配置。每个独立窗口、AppKit 宿主或需要覆盖的子树通过 `.eControlTheme(theme)` 注入。

```swift
import SwiftUI
import EMacUI

struct SharedSettingsExample: View {
    @State private var enabled = true

    var body: some View {
        ESettingsPage(maxContentWidth: 720) {
            EPageHeader(title: Text("Actions"), subtitle: Text("Choose the actions you use."))
            EItemRow {
                Label("Enabled", systemImage: "checkmark.circle")
                Spacer()
                EToggle("Enabled", isOn: $enabled)
            }
        }
        .eControlTheme(.standard)
    }
}
```

编辑弹层使用现有 `EForm` 的 content/actions 槽，不自行重复滚动与固定动作区。文案使用 `Text` 或 `LocalizedStringResource` 显式传入，基础库不引用应用本地化 key、资源、单例或业务模型。

组件回归见 `foundations/apple/Tests/EMacUITests/MacRecoveredCompositionTests.swift`。本轮改动仍需随共享库版本发布后更新消费方锁文件；本地 workspace 联调不是远程发布证明。

可操作的组合示例为 `foundations/apple/Sources/macOS/emac-playground/ERecoveredCompositionsPreview.swift`，公开入口 `ERecoveredCompositionsPreview()`。演示支持中英文、局部表单状态及排序，不写业务偏好。根目录的 Playground catalog 统一负责展示入口。
