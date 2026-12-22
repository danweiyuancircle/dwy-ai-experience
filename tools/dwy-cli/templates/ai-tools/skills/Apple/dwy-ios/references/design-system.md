# iOS 设计规范与组件复用

- AppleAppKit 项目先按 `dwy-apple-appkit` 的组件选型与迁移指南查同版本 `EIOSPlayground`。主题在 App 或独立 scene 根注入，沿用 iOS 的语义字号、动态字体和触控区域。独立图标按钮使用正方形命中框，符号等比居中。
- 0.32.0 起，行内使用 `ELoading()`，局部与整页使用 `.eLoading`，挂载范围决定哪些内容暂不可用。只需单个按钮等待时直接使用异步动作。

- 评审自定义 `.glass`、`.glassEffect` 或 `.floating` 时，先确认它悬浮在哪块可见内容上，并检查父容器是否把样式传给无关子控件。系统导航、工具栏和 sheet 采用平台外观；表单、列表和弹窗内部操作使用标准控件。分别验证可见外形与命中范围。使用 AppleAppKit 时参照其 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 的 Liquid Glass 适用范围。[Apple HIG · Materials](https://developer.apple.com/design/human-interface-guidelines/materials)

- 团队新 iOS 应用统一接入 AppleAppKit 的 `EIosKit`（旧名 `DesignKitIOS`），先核对已发布版本、Package.resolved、实际 checkout 与公开接口，不能引用本机源码路径作为正式依赖。App、扩展、独立 scene 按实际使用链接产品并在各自根装配 `EControlTheme`；`EThemeManager` 仍只管理用户明暗偏好。既有项目按授权范围迁移，不因启用本 Skill 自动升级依赖或全量改写页面。
- 页面使用 `dwy-apple-appkit` 定义的 `E` 组件入口。先直接使用锁定版本已有的组件，缺少组合时先组合现有 `E` 组件；仍无法满足时才在新 `E` 组件内部薄封装 SwiftUI/UIKit。业务组合放在 `BusinessUI/` 或既有同职责目录，通用组件补入基础库。
- 反馈按 `dwy-apple-appkit` 的反馈组件选型处理。短暂反馈用 `EToast`，页内持续提示及操作由页面实现，SwiftUI 提示、确认和错误用 `.eAlert`。
- 业务 UI 通过值、Binding、文案和动作回调接入；设备、账号、权益、持久化和任务所有权留在项目业务/装配层。`BizFoundation` 保持纯逻辑。
- 页面使用锁定版本对应的 `E` 导航、列表、标签页、工具栏、弹窗、分享和文件选择入口。系统导航、键盘、弹窗取消和认证品牌契约由组件保留。原生控件、菜单条目或品牌视图作为组件内部实现；锁定版本没有入口且当前无法封装时，按通用 Skill 记录最小例外。
- 设计规范应写清默认主题、语义 token、组件变体和状态、输入/选择的绑定契约、可访问性及目标系统矩阵；项目文档保存具体品牌与默认值，Skill 只保存平台约束。
- 与 macOS 同用途的组件遵循 `dwy-apple-appkit` 的双端命名约定。`EIosKit` 负责 iPhone 和 iPad 的触点、排版、导航、键盘与弹层呈现。iOS 库不能为共用外观而引入 AppKit 或 Mac UI 产品。
- 执行操作统一用 `EButton`，默认显示文字，传 `systemImage` 显示图文，再传 `iconOnly: true` 仅显示图标，弹出操作菜单用 `EMenu`。macOS 文字和图文按钮使用系统按钮背景。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停反馈交给系统。iOS 普通操作默认透明。macOS 的 `EMenu` 与 `EPicker` 保留系统指示器，只有长选中值需要限制宽度时才传 `selectedLabel`。iOS 文字菜单与下拉式 `EPicker` 使用单向下箭头。选项逐项设置与绑定类型一致的 `tag`。iOS 自定义复合标签自行布局指示器，纯图标菜单无需添加箭头。macOS 其余悬停、按下和焦点反馈由系统处理，iOS 触控区域至少 44 × 44 pt。持续选中使用 `.eActionSelected(_:)`，业务层无需指定位置、底色或按压样式。
- 并排操作按钮和菜单触发器按 `dwy-apple-appkit` 的同组配色规则验收。系统导航栏和工具栏使用原生整组外观。
- 使用布局参考中的 pt、安全区、容器相对布局及三档宽度验收。原型尺寸不应变成页面固定宽高；长文案、Dynamic Type、iPad 尺寸类别与输入法属于组件契约。
- Menu 动作与 Picker 选值分开；保留原生 ButtonRole、Binding、tag、焦点与输入。组件不读取产品单例、持久化业务偏好、猜测成功或接管应用路由。
- 公共文案保留原生可本地化类型或 Text/Label builder，用户原文与已解析 String 分开；库资源使用所属 target 的 bundle。Environment 和本地化实现按可用的 Apple SwiftUI Skill 查证，不把回调或高频任务状态放进全局主题。
- 通用组件的版本分支、原生玻璃、减少透明度和动态字体适配集中在 `EIosKit`；项目表达操作层级和 `eControlPlacement`，不在页面复制 `.glassEffect` / `.glass` 样式分支。内容卡不默认玻璃化，系统导航不重复叠材质。项目专属绘制确需新适配能力时先核对库接口，不用任意 View 包装器绕过边界。
- 遥控器方向盘、镜像控制等业务专用图形可在业务基础组件内自行适配，须记录具体文件、基础库缺口与验证边界；自行实现部分的系统适配、交互和可访问性由项目负责。模板的直接材质 API 仅通过 `BUSINESS_MATERIAL_SOURCES` 登记 `BusinessUI/` 下具体文件放行，平台依赖仍检查，禁止宽泛目录豁免或借此复制通用实现。空业务模板没有此类例外，既有项目按授权范围收敛散落的业务 UI。
- 展示、行为测试与最低/当前最新支持系统的实际交互分别验收；影响玻璃时覆盖 iOS 26 引入节点。模板的 `python3 -m unittest discover -s Tests -p 'test_*.py'` 检查版本、平台依赖、主题装配和通用材质边界，不能替代编译、语义审查和设备验收。候选或原型不标为稳定复用组件；基础库更新后各应用须更新锁定版本、重新构建并验证自己的入口。

- 从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。 iOS 仅悬浮的 `ECard(action:)` 使用交互玻璃，降低透明度时保持实色。
