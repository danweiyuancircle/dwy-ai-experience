# EMacUI 原型接入与状态

本轮已转为 iOS / macOS 分别设计、抽取的方案。总览见 `apple/Docs/DESIGN_SYSTEMS.md`，Mac 规范见 `apple/Docs/MACOS_DESIGN_SYSTEM.md`。0.8.0-beta.3 包含下述中性玻璃着色修正；锁定旧标签的应用须显式升级后才会生效。

## 按钮着色

悬浮在内容上方的一组操作才使用 floating。组内显式 secondary 的 EButton 使用原生中性玻璃，普通操作继续透明，主要操作可用 glassProminent，危险角色保留 danger 语义色。实际主题与材质下须核对图标对比度。适用范围见 [共享组件规格](./COMPONENT_SPECIFICATIONS.md#liquid-glass-的适用范围)。

带取消和确认按钮的对话框，打开上下文帮助文档时优先采用系统帮助按钮，放在底部与操作按钮相对的一侧。需要独立关闭入口时，采用与宿主相称的标准控件，保留可访问名称和 Esc 语义。紧凑布局应分别核对可见外形与点击范围。[Apple HIG · Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons#Help-buttons)

## 当前接口示例

- 字段或操作旁的简短说明使用 `EHelpButton(_:message:)`。按钮负责锚定 popover，包含它的 sheet 保持打开。
- 行内使用 `ELoading()` 或 `ELoading(Text("正在读取…"))`。局部遮罩用 `.eLoading(isLoading, title: title)`，窗口独占任务在窗口根节点加 `scope: .window`。等待可传 `onCancel`，任务进度单独使用 `EProgress` 或 `.eProgress`。任务结束或取消清理完成后由宿主复位。已有弹窗内嵌 `ELoading(title)`，避免叠加弹窗。
- 破坏性变更：已移除独立的窗口加载组件和修饰符。升级时将原展示绑定改为布尔值，使用 `.eProgress(isLoading, title: title, scope: .window, progress: ratio, onCancel: cancel)`。

### 可选菜单图标（0.8.0-beta.5）

EMenu 继续接受原生 Button / Toggle / Section / Menu：选项用 Text 表示纯文字，用 Label 表示图文。组件在原生 Menu 上设置 titleAndIcon 默认策略，兼容 macOS 27 的菜单图标默认隐藏行为；不为纯文字补默认图标。触发器的 Label / Text 由调用方独立提供，纯图标触发器直接使用 `EMenu(_:systemImage:content:)`。

EPicker 仅在 menu 分支使用图文策略，原生 tag、选中勾号、禁用与 Binding 保留；带图标选项的闭合选中值也遵循原生展示。segmented 分支不变。实际示例位于 `apple/Sources/macOS/edesign-kit-mac-playground/Fixtures/MenuExample.swift` 与 `apple/Sources/macOS/edesign-kit-mac-playground/Fixtures/PickerExample.swift`。

最低支持及各版本的编译、运行与未验范围统一记录在 `apple/Docs/PLATFORM_COMPATIBILITY.md`。锁定 0.8.0-beta.4 的消费项目须显式升级至 0.8.0-beta.5 才获得此改动。

以下代码可放在已链接当前源码 EMacUI 的 Mac target 中；部署最低 macOS 26。独立完整应用位于 `apple/Examples/MacControls/Sources/MacControlsGallery/MacControlsGallery.swift`。

```swift
import SwiftUI
import EMacUI

struct ControlsExample: View {
    @State private var name = ""
    @State private var mode = "standard"
    @State private var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            EField("名称", hint: "输入由应用保存") {
                ETextField("名称", text: $name)
            }
            EPicker("模式", selection: $mode) {
                Text("标准").tag("standard")
                Text("紧凑").tag("compact")
            }
            EToggle("启用", isOn: $enabled)
            EActionGroup {
                EButton("保存", emphasis: .primary) { print(name) }
                EButton("刷新", systemImage: "arrow.clockwise", iconOnly: true) {}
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
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift test --filter EMacUITests
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swift run MacControlsGallery
python3 -m unittest apple/Tests/test_templates.py
```

## 接入边界

- 正式消费通过已发布的固定版本/提交；不把本机 checkout 路径写入业务工程或提交锁文件。
- 应用继续负责业务动作、验证、持久化、Pro 门控、资源和本地化。
- 基础材质变更集中修改组件；消费项目更新版本后仍验证实际宿主布局和业务路径。
- 当前展示只验证部分交互；完整键盘、VoiceOver、窗口边缘下拉和 macOS 26 实机验收未完成，参见 Mac 规范的发布门槛。

## 轻提示 EToast

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 SF Symbol，颜色跟随状态。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

窗口提示使用标准磨砂圆角矩形和轻阴影，降低透明度时使用实色。提示底部居中，距内容底边 44 pt，宽度最多 360 pt。悬停或聚焦时暂停计时，键盘聚焦后可用 Esc、Return 或空格清除。

破坏性变更：旧消息绑定改为上述调用，移除独立通知组件。状态色枚举 `EStatusTone.failure` 统一改为 `.error`。

`MacControlHostTests` 验证短提示宽高、长文换行、正文字号变化，以及实际窗口宿主中的提示底部间距和内容尺寸。前台键盘与 VoiceOver 仍需交互验收。
