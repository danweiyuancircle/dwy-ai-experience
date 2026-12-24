# EMacKit 原型接入与状态

本轮已转为 iOS / macOS 分别设计、抽取的方案。总览见 `foundations/apple/Docs/DESIGN_SYSTEMS.md`，Mac 规范见 `foundations/apple/Docs/MACOS_DESIGN_SYSTEM.md`。0.8.0-beta.3 包含下述中性玻璃着色修正；锁定旧标签的应用须显式升级后才会生效。

## 按钮着色

普通文字和图文按钮沿用系统底色和尺寸，圆角取自主题的 `fieldRadius`。主操作取 `accent`，危险操作取 `colors.danger`。切换强调色不会重定义系统灰或危险色。

页内常驻操作栏在 `EActionGroup` 上设置 `.eControlPlacement(.contentToolbar)`。次要按钮使用系统无边框样式，图文标签的留白也可点击。持续状态由调用方绑定 `Toggle` 或设置 `.eActionSelected(_:)`。窗口工具栏继续使用 `.toolbar`。升级时，穷举 `EControlPlacement` 的代码需补上 `.contentToolbar` 分支。

悬浮在内容上方的一组操作才使用 floating。组内显式 secondary 的 EButton 使用原生中性玻璃，普通操作继续透明，主要操作可用 glassProminent，危险角色保留 danger 语义色。实际主题与材质下须核对图标对比度。适用范围见 [共享组件规格](./COMPONENT_SPECIFICATIONS.md#liquid-glass-的适用范围)。

带取消和确认按钮的对话框，打开上下文帮助文档时优先采用系统帮助按钮，放在底部与操作按钮相对的一侧。需要独立关闭入口时，采用与宿主相称的标准控件，保留可访问名称和 Esc 语义。紧凑布局应分别核对可见外形与点击范围。[Apple HIG · Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons#Help-buttons)

## 当前接口示例

- 字段或操作旁的简短说明使用 `EHelpButton(_:message:)`。按钮负责锚定 popover，包含它的 sheet 保持打开。
- 行内等待用 `EProgressView()`，任务进度用 `EProgressView("上传", progress: ratio, onCancel: cancel)`。只锁定当前区域用 `.eProgressView(running, title: title)`，必须独占当前窗口时在窗口根视图加 `scope: .window`。省略比例显示转圈，取消清理完成后再关闭。
- 破坏性变更：macOS 的 `ELoading` 和 `EProgress` 合并为 `EProgressView`，`.eLoading` 和 `.eProgress` 合并为 `.eProgressView`。显式类型 `ELoading.Scope` 改用 `EProgressScope`。`EIcon`、`EShareButton`、`EStatusMenu` 分别改用 `EImage`、`EShareLink`、`EMenuBarExtra`。菜单行和布局组件沿用原名。

### 下拉与非下拉选择

操作菜单使用 `EDropdown` 和 `EAction`。嵌套菜单使用相同入口，按需使用原生 Section 和 Divider。单选、多选使用 `selection:` 与 `options:`。绑定值是选项身份，标题可随语言变化。分段、内联和单选组用 `EChoicePicker`。迁移步骤见 `foundations/apple/Docs/MIGRATION.md`。

以下代码可放在已链接当前源码 EMacKit 的 Mac target 中；部署最低 macOS 26。独立完整应用位于 `foundations/apple/packages/macOS/eplayground/Hosts/MacControls/Sources/MacControlsGallery/MacControlsGallery.swift`。

```swift
import SwiftUI
import EMacKit

struct ControlsExample: View {
    @State private var name = ""
    @State private var mode = "standard"
    @State private var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            EField("名称", hint: "输入由应用保存") {
                EInputView("名称", text: $name)
            }
            EDropdown("模式", selection: $mode, options: [
                .init("standard", "标准"), .init("compact", "紧凑")
            ])
            EToggle("启用", isOn: $enabled)
            EActionGroup {
                EButton("保存", emphasis: .primary) { print(name) }
                EButton("刷新", systemImage: "refresh-cw", iconOnly: true) {}
                EDropdown("更多") {
                    EAction("重置") { name = "" }
                }
            }
        }
        .padding()
        .eControlTheme(EControlTheme(accent: .blue))
    }
}
```

根仓库执行：

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test --filter EMacKitTests
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift run MacControlsGallery
python3 -B -m unittest foundations/apple/Tests/test_kit_boundaries.py
```

## 接入边界

- 正式消费通过已发布的固定版本/提交；不把本机 checkout 路径写入业务工程或提交锁文件。
- 应用继续负责业务动作、验证、持久化、Pro 门控、资源和本地化。
- 基础材质变更集中修改组件；消费项目更新版本后仍验证实际宿主布局和业务路径。
- 当前展示只验证部分交互；完整键盘、VoiceOver、窗口边缘下拉和 macOS 26 实机验收未完成，参见 Mac 规范的发布门槛。

## 轻提示 EToast

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 Lucide SVG，仅图标跟随状态色，文字使用主题正文色。提示使用主题浮层背景和边框，底边距宿主底部 100 pt。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

窗口提示水平居中，使用圆角和轻阴影，宽度最多 360 pt。悬停或聚焦时暂停计时，键盘聚焦后可用 Esc、Return 或空格清除。

破坏性变更：旧消息绑定改为上述调用，移除独立通知组件。状态色枚举 `EStatusTone.failure` 统一改为 `.error`。

`MacControlHostTests` 验证短提示宽高、长文换行、正文字号变化，以及实际窗口宿主中的提示底部间距和内容尺寸。前台键盘与 VoiceOver 仍需交互验收。

### macOS 窗口与分组列表（4.1.0 起）

- 弹窗用 `ESheet`，标题栏操作直接放 `EButton`。弹窗标题栏和标签共享 `compactActionHeight`（标准 32 pt），独立窗口工具栏才用 `.toolbar`。分段选择使用 `EChoicePicker(.segmented)` 的原生尺寸档，按主题设置 `actionControlSize`，不单独拉伸背景。
- 工作区一律使用 `ETabBar`。简单页面绑定数组。宿主管理会话时传入只读数组、非可选选择绑定、`addTitle`、`status` 和增删回调，在完成确认后更新数组。不要在外部另画加号。
- 单操作列表用 `EItemGroup(.summary, maxVisibleRows: 3)` 或 `EItemGroup(.compact)`，行用 `EItemRow(systemImage:tint:action:content:)`。分组负责背景、圆角、分隔线和滚动。设置项仍用 `ESettingsGroup`。
- 普通图标用 `EImage(systemName:)`。仅原生 Image 参数或图像处理使用 `.native`，原生菜单着色用 `EImage.menuIcon`，Apple 登录品牌标志专用 `EImage.appleSignInLogo`。
