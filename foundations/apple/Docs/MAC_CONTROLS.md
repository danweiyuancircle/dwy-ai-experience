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

### 可选菜单图标（0.8.0-beta.5）

EMenu 继续接受原生 Button / Toggle / Section / Menu：选项用 Text 表示纯文字，用 Label 表示图文。组件在原生 Menu 上设置 titleAndIcon 默认策略，兼容 macOS 27 的菜单图标默认隐藏行为；不为纯文字补默认图标。触发器的 Label / Text 由调用方独立提供，纯图标触发器直接使用 `EMenu(_:systemImage:content:)`。

EPicker 默认使用系统 Picker 的 menu 样式，长语言名称可显式使用 selectedLabel 限宽，原生 tag、选中勾号、禁用与 Binding 保留；带图标选项的闭合选中值也遵循原生展示。segmented 分支不变。实际示例位于 `foundations/apple/packages/macOS/eplayground/Fixtures/MenuExample.swift` 与 `foundations/apple/packages/macOS/eplayground/Fixtures/PickerExample.swift`。

最低支持及各版本的编译、运行与未验范围统一记录在 `foundations/apple/Docs/PLATFORM_COMPATIBILITY.md`。锁定 0.8.0-beta.4 的消费项目须显式升级至 0.8.0-beta.5 才获得此改动。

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
            EPicker("模式", selection: $mode) {
                Text("标准").tag("standard")
                Text("紧凑").tag("compact")
            }
            EToggle("启用", isOn: $enabled)
            EActionGroup {
                EButton("保存", emphasis: .primary) { print(name) }
                EButton("刷新", systemImage: "refresh-cw", iconOnly: true) {}
                EMenu("更多") {
                    Button("重置") { name = "" }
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
