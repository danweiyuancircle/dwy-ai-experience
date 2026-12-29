# iOS 设计规范与组件复用

## 从任务选组件

先按任务和可用宽度组合导航、列表、卡片与表单。下表提供示例，业务层决定页面结构、操作位置与内容顺序。自定义内容读取 `@Environment(\.eControlTheme)`，按角色取 `radius.field`、`radius.card`、`radius.group`、`spacing.cardInset` 和 `spacing.pageInset(horizontalSizeClass:)`。原生列表与卡片已有的边距、底色和分隔线只应用一次。保留动态字体与最小触控范围。

先确认项目锁定的 AppleAppKit 版本。以下按 5.1.2 源码说明，旧项目用锁定版本的同类能力。示例取自 `foundations/apple/packages/iOS/eplayground/Fixtures/`，逐一核对可用 API。禁止把 Mac 的页面类型、鼠标悬停或固定阅读宽度直接移到手机上。

| 任务 | 结构和交互 | 可复制示例 |
|---|---|---|
| 浏览设备、快捷指令、进程 | 需要同时看标题和副信息时用原生 List。行首图标、主副标题、行尾状态或操作。进入详情和行尾操作分开，保留原生侧滑，关键动作有可见入口。 | SwipeActionExample、DropdownExample |
| 浏览应用、图片或素材 | 主要靠图标识别时用 LazyVGrid 和 ECard。按可用宽度、文字和字号决定列数，辅助字号可切到摘要行。单一动作使用 ECard(action:)，有独立操作时用静态卡片与同级按钮。 | CardExample、ActionExample |
| 搜索、分类与结果 | 导航内优先 searchable，已有页内工具区可用 EInput。少量互斥条件用 ESegmented，放不下用 EDropdown。筛选后保留输入和清除入口。 | InputExample、SegmentedExample、DropdownExample |
| 编辑与提交 | EForm 包含 EField 和 EInput，错误紧随字段，取消保留原值。提交放在 actions 或系统工具栏，避免重复。弹层沿用 ESheet。 | FormExample、FieldExample、SheetExample |
| 偏好与属性 | ESettingsGroup 分组，ESettingsRow 放开关和选项，ELabelValue 展示只读信息。长值允许换行，可复制值加 ECopyButton。 | SettingsGroupExample、LabelValueExample、CopyButtonExample |
| 加载、空白、失败 | 初次空白给创建入口，无匹配给清除筛选，失败给恢复动作。EStateView 占结果区域，刷新尽量保留旧内容，EProgress 表示局部工作。 | StateViewExample、ProgressExample |

采用 EControlTheme 的语义字号与颜色。外边距由 spacing.pageInset(horizontalSizeClass:) 决定，卡片使用 cardInset，分组之间用 section，同组控件用 controlGroup。宿主和组件只留一层内边距。使用当前版本已收录的 Lucide 名称，实际应用图标保留原图。

## 组件边界与验证

新增组件先核对至少两个实际复用场景，现有接口够用时直接组合。摘要行、管理工具区和网格属于候选布局，勿假设已有同名页面 API。完整评审表见 `foundations/apple/Docs/IOS_DESIGN_SYSTEM.md`。检查 375、393、430 pt 和 iPad 分屏，覆盖中英文、深浅色、辅助字号、VoiceOver、键盘与操作恢复。

- App 和独立 scene 在各自根注入主题，沿用语义字号、动态字体与触控区域。独立图标按钮使用正方形命中框，图标等比居中。

- AppleAppKit 5.1.2 源码中，`EIcon("star")` 和 `EButton` 等组件接收 Lucide 名称。旧系统符号名称按语义迁移。用 iOS Playground 的「主题与设计令牌」检查浅色、深色与增强对比度，保留系统导航、菜单和浮动操作的原生交互。

- 评审自定义 `.glass` 或 `.glassEffect` 时，先确认它悬浮在哪块可见内容上，并检查父容器是否把样式传给无关子控件。系统导航、工具栏和 sheet 采用平台外观；表单、列表和弹窗内部操作使用标准控件。分别验证可见外形与命中范围。[Apple HIG · Materials](https://developer.apple.com/design/human-interface-guidelines/materials)

- 行内进度提示与局部阻断按实际操作范围选择。短暂反馈、持续提示和需要确认的警告分别呈现。
- 业务 UI 通过值、Binding、文案和动作回调接入；设备、账号、权益、持久化和任务所有权留在项目业务/装配层。`ProdBiz` 保持纯逻辑。
- 保留系统导航、键盘、弹窗取消和认证品牌契约。
- 设计规范应写清默认主题、语义 token、组件变体和状态、输入/选择的绑定契约、可访问性及目标系统矩阵；项目文档保存具体品牌与默认值，Skill 只保存平台约束。
- iPhone 和 iPad 的触点、排版、导航、键盘与弹层单独实现，不依赖 macOS UI。

- 同组按钮和菜单保持语义配色一致，系统导航栏和工具栏采用原生外观。
- 使用布局参考中的 pt、安全区、容器相对布局及三档宽度验收。原型尺寸不应变成页面固定宽高；长文案、Dynamic Type、iPad 尺寸类别与输入法属于组件契约。
- Menu 动作与 Picker 选值分开；保留原生 ButtonRole、Binding、tag、焦点与输入。组件不读取产品单例、持久化业务偏好、猜测成功或接管应用路由。
- 公共文案保留原生可本地化类型或 Text/Label builder，用户原文与已解析 String 分开；库资源使用所属 target 的 bundle。Environment 和本地化实现按可用的 Apple SwiftUI Skill 查证，不把回调或高频任务状态放进全局主题。
- 版本分支、原生玻璃、减少透明度和动态字体适配集中在组件内部。内容卡不默认玻璃化，系统导航不重复叠材质。
- 遥控器方向盘、镜像控制等业务专用图形可在业务基础组件内自行适配，须记录具体文件、基础库缺口与验证边界；自行实现部分的系统适配、交互和可访问性由项目负责。
- 展示、行为测试与最低和当前支持系统的实际交互分别验收。影响玻璃时覆盖 iOS 26 引入节点。
