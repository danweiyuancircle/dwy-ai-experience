# iOS 设计规范与组件抽取方案

日期：2026-11-12。状态：第二版设计基线，已补齐 Skill 对照细则；组件实现、迁移和设备验收尚未完成。

完整组件目录与交付标准见 `foundations/apple/Docs/UI_FOUNDATION_PLAN.md`；tokens 和配置遵循 `foundations/apple/Docs/DESIGN_TOKENS.md`、`foundations/apple/Docs/DESIGN_CONFIGURATION.md`。本文件负责 iOS 的平台差异，不重复维护另一份全局 token 表。

## 平台目标

- iOS / iPadOS 26.0 起，回归覆盖 iOS 26 和最新支持的大版本。
- `EIosKit` 只负责平台 UI。业务配置留调用方；公共语义和现有主题枚举沿用 `EMacKit / EIosKit`。
- 系统栏沿用原生外观。自定义组件按用途和降低透明度设置选择 Liquid Glass 或常规材质。
- iPhone、iPad、安全区、横竖屏、系统键盘、Dynamic Type、VoiceOver、外接键盘与指针都属于验收范围；不以屏幕尺寸推断只有触摸输入。

## 视觉与交互规范

| 维度 | iOS 约定 |
|---|---|
| 层级 | 系统导航和弹层采用系统外观。主次操作和短暂浮层可使用原生玻璃，列表、表单和卡片的正文保持清晰。见[共享组件规格](./COMPONENT_SPECIFICATIONS.md#liquid-glass-的适用范围)。 |
| 字体 | `.eControlTheme(.standard, textSize: .large)` 相对系统放大一档，`.small` 缩小一档，`.standard` 跟随系统。保留辅助字号。正文、说明、标题使用可缩放语义字体，允许多行；不全局复制 Mac 的固定字号 |
| 触点 | 通用主要交互以 44pt 级舒适触点为设计基准，小字形通过外围命中扩展；独立处理布局尺寸与实际触点 |
| 色彩 | 使用动态语义颜色；品牌强调可注入，错误/危险与禁用保持独立语义；ADBox 的蓝色不是库的固定品牌 |
| 布局 | 主操作可按移动端场景全宽；遵循安全区和键盘避让；iPad 不直接放大手机固定卡片 |
| 反馈 | 优先原生交互；按压缩放只用于适合的内容按钮，尊重减少动态效果；玻璃按钮不再叠一套重复按压动画 |
| 触觉 | 封装平台能力，是否启用由应用注入；不读取 ADBox 的 remote.haptics 设置键 |
| 导航 | 返回与关闭保持不同语义；优先原生导航/Sheet，确有自定义需求再使用公共页头 |

44pt 是通用舒适目标，不意味着未经评估把 ADBox 所有冻结尺寸直接改成 44；每个既有入口先核对命中和布局，再迁移。

## 布局与明确验收矩阵

- 布局统一使用 pt。原型基准为 393×852 pt，用来表达布局意图，不写死开发页面宽高。
- 必验宽度为 375 / 393 / 430 pt，分别检查表单、列表、底部固定动作与弹层；同时覆盖长文案和字号放大，不允许关键截断、横向溢出或不可点击。
- 页面优先使用 stack、grid、Spacer、safeAreaInset、容器相对布局；不用 UIScreen.main.bounds 换算主布局，也不用绝对 offset 拼页面。固定比例实体控件允许固定 pt，但外层必须自适应。
- 前景内容遵循安全区；只有背景/适用遮罩延展，不能写死刘海、状态栏或 Home 条高度。键盘出现、旋转与 iPad 尺寸类别变化后，当前字段及提交/取消动作仍须可达。

## 弹层、锚点与当前目标

- 需要指向入口的 popover，及可能呈现为 popover 的 confirmationDialog，关联实际触发按钮或行；不要统一挂在外层 ScrollView 或全局根。记录当前业务对象与来源 scene，列表复用或选择变化不得让确认动作串目标。
- iPhone popover 可适配为 sheet，垂直紧凑环境可全屏；iPad/常规尺寸类别按实际呈现验收，不承诺始终出现箭头。
- 允许系统选择方向时使用不指定 arrowEdge 的原生重载。按尺寸类别验证弹层。
- 验证触发、滚动、边缘、旋转/窗口变化、取消再开、原目标确认与焦点/键盘恢复。编译或起终点截图不能证明锚点和动态过程正确。

## 组件与实际来源

以下 ADBox 路径相对 ADBox 仓库根，目标路径相对基础库仓库根。

| 组件族 | ADBox 当前来源 | 提取与改造边界 |
|---|---|---|
| 操作/图标按钮 | `foundations/apple/packages/Foundation/DesignKit/ButtonStyles.swift`；各页 Button label | 封装原生 Button 的层级、Label、busy、disabled、role；现有 PressStyle 是样式，不是完整按钮 |
| 动作菜单/单选 | `ios/TVRemote/Features/Global/Settings/SettingsView.swift`、`ios/TVRemote/Features/RemoteControl/Apps/AppsView.swift`、`ios/TVRemote/Features/DeviceConnection/ADBGuide/ADBGuideView.swift` | Menu 与 Picker 分开；保留 Binding、tag、禁用项与系统菜单语义，不把动作菜单当选值器 |
| 输入/密码/搜索 | `ios/TVRemote/Features/DeviceConnection/Discover/DeviceEditSheet.swift`、`ios/TVRemote/Features/RemoteControl/Shortcuts/ShortcutsView.swift` 等 | 通用外壳不负责 IP、端口、命令或账号校验；不截断正在组合的中文，不自动改写值 |
| 表单行/设置行 | `ios/TVRemote/Features/Global/Settings/SettingsView.swift` 与编辑表单 | 接收标签、说明、错误与内容槽；保持移动端排版，长文案/错误可换行 |
| 页头/弹层头 | `foundations/apple/packages/Foundation/DesignKit/PageHeaderBar.swift` | 分开返回与关闭 API；补可访问名称、触点和长标题评估，不机械复制当前 30×34 的返回按钮框 |
| 非模态提示 | `foundations/apple/packages/Foundation/DesignKit/ToastView.swift`、`foundations/apple/packages/Foundation/DesignKit/NoticeAlert.swift` | 展示内容与宿主状态分开；覆盖初始消息、替换、取消、销毁和计时；重要失败不靠短暂 toast 承载 |
| 输入弹窗 | `foundations/apple/packages/Foundation/DesignKit/InputDialog.swift` | 只抽可复用呈现和动作；字数上限由业务策略决定，取消标题由应用本地化提供，不依赖应用 loc 单例 |
| 进度遮罩 | `foundations/apple/packages/Foundation/DesignKit/BlockingProgressOverlay.swift` | 显示进度和可选取消动作，不启动任务、不自行设置超时、不把取消显示成成功 |
| 分享/收键盘/触觉 | `foundations/apple/packages/Foundation/DesignKit/ShareSheet.swift`、`foundations/apple/packages/Foundation/DesignKit/KeyboardDismiss.swift`、`foundations/apple/packages/Foundation/DesignKit/Haptics.swift` | UIKit 适配留本端；分享锚点、多 scene、滚动不被手势拦截、偏好注入须验证 |

通用组件落在 `foundations/apple/packages/iOS/ekit/UI/Design/`。建议按 Controls、Feedback、Presentation 分组，随着实际抽取创建，不预先铺空目录。

## 不直接复制的内容

- `ios/TVRemote/Features/RemoteControl/Remote/RemoteControls.swift` 的 DPad 依赖 `RemoteKey`，属于 ADBox 遥控业务；可复用的图标按键视觉可用基础按钮表达，方向盘整体不进入通用库。
- `foundations/apple/packages/Foundation/DesignKit/Palette.swift` 的 gold 实际是 ADBox 蓝强调色；保留业务别名兼容，公共主题使用 accent 等语义。
- `foundations/apple/packages/Foundation/DesignKit/ControlTokens.swift` 中已有桌面规格，不能整体作为 iOS 规范搬入库。
- 完整连接页、付费墙、设备信息、文件管理、录屏抓包生命周期及账号状态留业务；认证品牌按钮复用既有认证 UI 产品。

## 接口约束

- `EButton` 保留 LocalizedStringKey / LocalizedStringResource 或 Text/Label builder 的本地化语义，接收 emphasis、原生 role、isBusy、action；用户原文与已解析 String 用明确路径表达，disabled 与 onSubmit 等继续用原生修饰符。
- `EButton` 隐藏标题时仍要求明确可访问名称；Lucide SVG 与品牌图片都可作为 Label，不在库里加载网络图片。
- `EPicker<Selection>` 使用强类型 Binding 和原生选项 builder，不把枚举转换成 String/Any；同一组互斥值由一个选择绑定表达。
- 文本框不擅自 trim、补默认值或保存历史；输入配置、验证和提交由应用负责，密码继续使用 SecureField。
- 组件只负责展示 busy，不执行网络请求或捕获业务异常；购买、权限、设备归属、成功提示的业务判定由调用方负责。
- 所有新 API 发布前以实际抽取用例和独立示例验证；不为了两端命名对称增加无实际职责的 wrapper。

## 系统弹框

在当前 scene 的稳定视图挂载 `.eAlert`，危险操作明确标记角色。打开时固定目标，列表选择改变不能重定向已展示的确认操作。错误绑定为非 nil 时显示原文，关闭清空，不隐式重试。

```swift
EButton("删除") { showConfirm = true }
    .eAlert("确认删除？", isPresented: $showConfirm) {
        Button("取消", role: .cancel) {}
        Button("删除", role: .destructive) { deleteSelectedItem() }
    } message: { Text("此操作无法撤销。") }
    .eAlert(Text("删除失败"), error: $errorMessage, dismissTitle: Text("知道了"))
```

## 实施与验收

1. 提高基础库 iOS 清单、iOS 模板及相关文档到 26.0，保留其他模块已发布接口；iOS 旧兼容版发布策略不在组件库中实现。
2. 先抽按钮、表单和选择，再抽提示及呈现。每类都有公开接口示例、状态表和有意义的交互/边界测试。
3. 建立不依赖 ADBox 的展示 target，运行 iOS 26 与当前最新支持大版本，按已知差异增加具体版本。覆盖 375/393/430 pt、长文案/Dynamic Type、iPad 弹层锚点、旋转、安全区、键盘、VoiceOver、减少透明度/动态效果和增加对比度。
4. ADBox 本地 wrapper 先薄接公开组件，保留既有业务行为；使用已发布固定版本后再删除被替代实现。不能用最新工作树冒充 ADBox 已锁定版本。
5. iOS 26 与最新支持版本验证原生材质、降低透明度和动态过程；均验证输入法、焦点和确认/取消/失败链路，不以截图或构建代替操作。

官方依据：

- [Designing for iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios)
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- [Native controls](https://developer.apple.com/documentation/swiftui/controls-and-indicators)

## 轻提示 EToast

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 Lucide SVG，颜色跟随状态。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

单行提示使用胶囊，换行时使用圆角矩形。iOS 26 及以上的自动或浮动位置使用 Liquid Glass。降低透明度、旧系统或不使用玻璃的位置采用实色。旧通知宿主改为根视图挂载。重试、撤销和表单校验由页面自行实现。

## 通用加载

带标题的加载遮罩按可用高度自动布局。宽裕时使用竖排面板和独立取消区，紧凑时使用横向胶囊和带辅助功能名称的关闭按钮。无标题时使用紧凑样式。

行内使用 ELoading() 或 ELoading(Text("加载中…"))。局部加载挂在卡片或内容区域，整页加载挂在 NavigationStack 外层。仅阻止被修饰容器内的交互。加载不跨窗口或已独立呈现的 sheet。

~~~swift
NavigationStack {
    LibraryView()
}
.eLoading(isLoading, title: Text("加载中…")) {
    loadTask?.cancel()
}
~~~

取消回调仅请求取消。宿主负责在成功、失败和取消清理完成后关闭加载。无需取消时省略回调。有确定进度时使用 EProgress 或 .eProgress。

## 按钮图标

导航栏外，文字和图文按钮的标签最小宽度为 80 pt，触控高度至少 44 pt。系统玻璃材质会额外留出边距。长标题按内容扩展，按钮组仍可等宽铺满。纯图标按钮保留方形触控区，系统导航栏沿用原生布局。

标准功能图标统一使用 ELucide 的 Lucide SVG。图文按钮用 `EButton` 并传 `systemImage`，仅显示图标时再传 `iconOnly: true`，标题保留为辅助功能名称。两类按钮共用图标尺寸、字重和 Dynamic Type 缩放，符号等比居中。纯图标操作和标准图标菜单使用正方形占位，与图文操作共享透明静态外观和按下反馈。默认图标区域为 20 × 20 pt，触控区域至少 44 × 44 pt。页面只传操作语义与符号名。

## Liquid Glass 的使用位置

| 位置 | 组件组合与默认表现 |
|---|---|
| 系统工具栏、导航栏 | 系统负责整组材质。设置等纯图标操作直接用 `EToolbarIconItem(Text("设置"), systemImage: "settings") { … }`，传入本地化名称即可。 |
| 覆盖在内容上的独立操作区 | 在 EActionGroup 上设置 .eControlPlacement(.floating)。子按钮继承场景，主要操作使用品牌强调色，次要操作使用中性玻璃。 |
| 主次操作 | 默认 `.automatic` 下，iOS 26 起主要操作使用强调色玻璃，次要操作使用中性玻璃。普通按钮、菜单触发器和分享默认使用 plain。 |
| 短暂反馈 | EToast 与 .eProgress 的进度面板使用玻璃，面板内的取消操作不再叠加玻璃。 |
| 列表、表单、设备卡片 | 正文使用内容表面。可对局部操作设置 `.eControlPlacement(.content)` 保持常规样式。 |

默认普通浅色采用冷白主题，分组底色 #F5F5F7 配白色卡片，深色分组底色 #1E1E20 配 #2C2C2E 卡片，不透明主按钮使用 #076BE3 配白字。普通深色保留 UIKit 动态系统蓝，品牌入口可替换强调色对。增加对比度时使用独立高对比色对。降低透明度时，操作回到常规样式，反馈面板使用实色。对 EControlPlacement 做穷举匹配时需包含新增的 automatic。

每个独立场景在根视图注入一次 eControlTheme。品牌色从主题传给标准控件，危险操作仍使用语义色。系统工具栏内无需自绘圆底、模糊或描边。检查浅色、深色、提高对比度和减少透明度下的图标可读性。

参考：[Apple 的 Liquid Glass 采用指南](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)。

## 任务弹框与操作卡片

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

`ECard(action:)` 的正文不嵌套按钮。仅显式 `.floating` 操作在 iOS 26 及以上、允许透明效果时使用交互玻璃。
