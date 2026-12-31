# 全局设计 Tokens 规范

2026-12-31。下表按 AppleAppKit 5.3.0 的标准主题核对。语义名称用于对照两端角色，实际属性以各平台的 `EControlTheme` 为准。

## 警告色（AppleAppKit 5.3.0）

AppleAppKit 5.3.0 起，警告文字和图标用 `theme.colors.warning`，鲜橙角标背景用 `theme.colors.warningFill`，浅底用 `theme.colors.warningSurface`。`EBadge` 和 `ETag` 传 `tone: .warning` 即可。角标按对比度自动选择黑色或白色数字，标签保留警告色文字。

在两端 Playground 的角标示例中对照数字角标和图文标签，分别切换浅色、深色及增强对比度。自定义主题应同时检查三种颜色，避免用同一个橙色覆盖所有用途。

## 专业版操作（AppleAppKit 5.2.0）

专业版入口使用 `EProActionButton` 或 `.eProLock(_:placement:hint:)`。主次按钮分别用 `.primary`、`.inline`，列表用 `.row`，工具卡片用 `.tile`，纯图标用 `.icon`。原生菜单使用 `EAction(lockedHint:)`，受限时传本地化提示，由菜单的唯一图标位显示锁；免费或已解锁时传 `nil`。业务页面禁止自行叠放、偏移或拼接付费锁。系统权限、密钥库和文件访问错误独立展示。

权益尚未加载时先等待确认，不提前显示锁或放行。展示和执行使用同一权限判断，免费用户仍能点击查看解锁说明。取消购买丢弃操作，购买成功后只接续仍有效的操作，删除、卸载和恢复默认须保留用户确认。验证明暗外观、长标题、辅助功能、加载中、免费、已购及过期状态。

```swift
EProActionButton(Text("导出"), isLocked: locked, lockedHint: Text("需要专业版"),
                 emphasis: .secondary, action: requestExport)
```

`requestExport` 由宿主检查权限再导出。仅需标记时把修饰器放在图标或标签上，整行仍只有一个点击目标。主次按钮锁标标准尺寸在 iOS 为 13 pt，在 macOS 为 11 pt。行尾及卡片为 12 pt，纯图标在 iOS 为 11 pt，在 macOS 为 10 pt。

## 1. 基本原则

全局表示“同一平台内有唯一、完整的默认设计来源”，不表示 iOS 与 Mac 使用相同数字。两端独立维护默认值与实现，共用可理解的语义名称和既有 EMacKit / EIosKit 能力。

采用三层：原始值 → 语义角色 → 组件规则。页面和业务组件使用语义/组件层；原始值集中在定义处，不能散落各页。

首版使用原生 Swift 类型、平台语义颜色与必要的资源目录。没有多工具同步需求时不另建 JSON/CSS token 引擎、代码生成器或远端热配置；未来需要设计工具同步时再扩展唯一来源，避免两份并列真相。

## 2. 默认设计

- 两端默认风格均为中性底色、清晰文字、蓝强调、克制分隔和原生材质。平台控件密度、触点、导航和呈现分别遵循各端规范。
- 普通浅色采用冷白主题，深色和增加对比度保留独立映射；静态不透明色对已计算对比，明暗、玻璃与增加对比度的真实界面仍须验证，不能把“已过 AA”注释当作当前组件组合的验收结果。
- 自绘内容读取主题语义色，原生控件保留系统动态色。危险、错误和焦点不被品牌覆盖。
- 默认配置开箱可用；业务无需逐个配置颜色、圆角或字号。

## 3. 三层模型

| 层 | 内容 | 变更影响 |
|---|---|---|
| 原始值 Primitive | 自有品牌色、必要的间距/曲线基础值、图标比例；系统颜色直接引用系统 API | 由设计维护，不直接暴露给所有页面随意覆盖 |
| 语义 Semantic | background、surface、text.primary、accent、danger、spacing.section 等用途 | 同平台整体主题与明暗/辅助功能解析 |
| 组件 Component | button.primary、field.error、toolbar.action、notice 等已成立的规则 | 特定组件族；原生控件能管理的值不重新手算 |

这些是规范中的语义路径，不是已经存在的 Swift API。发布前在各平台以类型化结构表达，禁止 String 字典查 token 或 Any 类型擦除。

## 4. 全局 token 目录

| 类别 | 必须定义的语义 | 平台边界与规则 |
|---|---|---|
| 颜色 | background、surface、elevatedSurface、text.primary/secondary、separator、accent/onAccent、success、warning、warningFill、warningSurface、danger、selection | UIKit / AppKit 动态语义色各自映射；不能把 separator 当正文色 |
| 排版 | title、sectionTitle、body、secondary、caption、monospaced、数字/状态所需角色 | iOS 语义字体/Dynamic Type；Mac 系统字体及产品字号；禁止统一固定成一套 13/14pt |
| 间距 | inline、controlGroup、fieldLabel、formRow、group、section、pageInset | 内部使用离散尺度；首批从 ADBox 实际间距归并，明确使用场景后固定，不追求所有现有数字原样保留 |
| 尺寸 | iconGlyph、iconHit、control、field、search、row、toolbarAction、contentWidth | 字形与触点分开；iOS 通用舒适触点以 44pt 级为基准，Mac 使用本端规范/原生 controlSize；都允许内容撑高 |
| 圆角 | field、card、group、浮动控件/容器适配 | 系统负责的按钮/窗口圆角交系统；自绘字段/卡片才引用 token，优先同心几何 |
| 边线 | border、separator、selectionBoundary、focus 各自独立 | UI 尺寸统一用 pt，禁止用 px 或屏幕倍率反算线宽。自绘控件使用 `theme.borderWidth`，默认 1pt，系统焦点由系统绘制 |
| 层次 | content、navigation、floatingAction、popover、modal 的用途 | 材质与呈现分别处理；zIndex 只在局部宿主定义，不发布全局任意层级数字表 |
| 图标 | inline、control、navigation、status 的字形尺寸/weight/rendering | 功能图标统一使用 ELucide 的 Lucide SVG；品牌图片由应用传入，不用 emoji |
| 动效 | feedback、selection、expand、presentation 的角色 | iOS/Mac 曲线与幅度分别决定；原生反馈优先，减少动态效果时提供对应策略 |
| 材质 | contentSurface、navigation、floatingAction、modalSurface | iOS 26 与 Mac 26 按场景用玻璃；不提供“所有控件统一透明度”开关 |

### 4.1 默认色与系统映射

下表中的冷白配色只用于普通浅色。深色和增加对比度时，背景、正文与分隔线保留平台动态映射。

| token | 默认值 / 策略 | 覆盖规则 |
|---|---|---|
| accent / onAccent，普通浅色 | #076BE3 / #FFFFFF | 品牌覆盖时同步定义 onAccent 并验证对比 |
| accent / onAccent，普通深色 | 系统蓝，iOS 配黑色，macOS 按亮度选择黑色或白色 | 仅用于不透明强调底，原生玻璃保留系统前景 |
| accent / onAccent，增加对比度浅色 | #1E40AF / #FFFFFF | 自有品牌色的高对比映射，不能关闭系统增加对比度效果 |
| accent / onAccent，增加对比度深色 | #93C5FD / #0A1A33 | 同上；静态色对目标至少 7:1，实际材质仍单独验收 |
| text.primary / secondary | 普通浅色 #20262C / #64707B | 不允许产品为了品牌整体覆盖正文或降低对比 |
| background / surface | 双端浅色 #F5F5F7 / #FFFFFF，深色 #1E1E20 / #2C2C2E | 封装在本端资源/映射中，随外观及系统设置变化 |
| elevatedSurface | 原生 popover/sheet/面板背景；自绘卡只用本端 surface 与明确分隔 | 不默认给内容卡套玻璃 |
| border | `theme.colors.border` 在 iOS 浅色为 #DEDEE3、深色为 #3A3A40，macOS 保留系统分隔色 | 卡片与输入框等自绘控件使用，增强对比度时单独适配 |
| separator | 普通浅色 #E8EBEF | 普通分隔线使用，系统边线不额外叠画 |
| danger / warning / success | 危险色浅色 #C3313E、深色 #FF6C78，警告使用文字、填充和浅底三种主题色，成功使用动态色 | 危险色不能被 accent 覆盖，状态仍包含文字或必要图标 |
| selection / focus | 普通浅色 iOS 自绘选择底为 #F1F4F7，macOS 自绘选中行叠加 20% 的 #3282E6，原生控件保留系统选择和焦点机制 | 自绘选中条只有在原生机制无法覆盖时引用本端语义，不用颜色单独表达 |

iOS 左滑操作使用 `ESwipeAction`。删除传 `role: .destructive`，组件同时保留系统危险角色并应用动态红色。警告传 `tone: .warning`，组件应用动态橙色。普通动作沿用系统外观。应用传标签和回调，危险角色优先于传入的其他状态；确认删除的交互由调用方决定。

强调色对的静态 sRGB 对比计算：普通浅色 5.17:1、普通深色 4.72:1、增加对比度浅色 8.72:1、增加对比度深色 9.64:1。此计算只覆盖表中不透明色对；不是整套 UI、材质、disabled 或高对比模式的视觉通过证明。品牌替换也要重新验证，不能只改 accent 留下不匹配的前景。

### 4.2 排版与几何默认表

| 语义 | iOS 默认 | Mac 默认 |
|---|---|---|
| typography.title | 系统 .title2 | 系统 .title2 半粗体，页面标题用 pageTitle |
| typography.sectionTitle | 系统 .headline | 系统 .headline |
| typography.body | 系统 .body | 系统 .body |
| typography.secondary / caption | 系统 .subheadline / .caption | 系统 .subheadline / .caption |
| typography.monospaced | .body.monospaced()，用于原文/数字等合适内容 | 同语义，本端系统字体及产品字号 |
| spacing.inline / controlGroup | 4 / 8 pt | 4 / 8 pt |
| spacing.fieldLabel | 6 pt | 6 pt |
| spacing.formRow / group | 12 / 16 pt | 8 / 12 pt |
| spacing.section | 24 pt | 20 pt |
| spacing.pageInset | iPhone 16 pt；iPad 常规内容区 24 pt | 主内容 20 pt |
| spacing.cardInset | 16 pt | 14 pt |
| size.iconGlyph | 普通操作 20 pt | 内容 16 pt，工具栏 13 pt |
| 图标操作 | 最小触点 44×44 pt | 内容布局边长 28 pt，工具栏与浮动布局边长 26 pt，系统管理原生底板 |
| size.action / field / search | 最小 44 pt，允许内容撑高 | 标准均为 36 pt，字段和搜索可独立覆盖 |
| radius.field / card | 12 / 16 pt | 9 / 12 pt |
| radius.button / window / native presentation | 原生样式/容器几何 | 原生样式/容器几何 |

页面读取环境主题，表中数值只供验收。Mac 取 `fieldRadius` 和 `cardRadius`，iOS 取 `radius.field`、`radius.card` 和 `radius.group`。自绘圆角矩形使用连续曲线，系统控件保留原生外形。描边取 `borderWidth`，统一以 pt 计。

Mac 通过 `applyingDensity` 在场景根切换紧凑、标准、宽松三档，动作高度分别为 32、36、40 pt。iOS 保留动态字体和最小触控范围。

macOS 的命中范围和原生可见底板分别验收。系统可根据版本、控件类型和尺寸档调整底板，业务页面不固定系统底板的像素高度。

### 4.3 反馈与动态策略

- button/menu/picker/toggle 的普通反馈优先系统实现；不重复叠加自绘按压 spring。
- 自绘区域的选择/布局变化只在对应平台规范允许时动画，尊重减少动态效果；后台保活页命中、tab 切换等已有稳定性约束优先于装饰动画。
- 简短非关键成功 toast 默认显示 2 秒，消息替换取消旧计时；读屏开启时提供合适公告，焦点/交互落在提示内容时不强行计时移除。重要错误和需要用户选择的状态不走该计时策略。
- 需要长时间阅读或用户操作的 notice 使用可关闭持久呈现。禁止把全局 toast 时间当作业务请求超时。
- 动画曲线优先复用 EMacKit / EIosKit 已有角色；新参数只有在真实动态验收后加入，系统拥有的过渡不在 token 中仿制一遍。

## 5. 组件级规则示例

| 组件族 | 规则 |
|---|---|
| primary button | 强调色/对比前景、原生主操作语义；busy 仍保留标签 |
| secondary button | 清晰次级层次；不能因全局 tint 与主按钮失去区分 |
| destructive action | 原生 role 与危险色语义独立于品牌，确认策略由业务决定 |
| icon action | 图标与命中边界独立；accessibilityLabel 必填，不能只靠 tooltip |
| input | 正常/聚焦/禁用/校验组合；错误含文字，保留原生编辑器与输入法 |
| selection | selected 与 focus 可共存，禁用项不可选；当前值必须可识别 |
| card / row | 内容层底色、分隔和选择边界；普通内容卡不自动加玻璃 |
| feedback | success/warning/error 状态含文字和必要图标；重要错误可被持续读取 |

不要给每个属性都生成 public token。原生控件已保证的 hover/focus/disabled 效果通过原生样式保留；只有真实定制需求才增加可维护的组件规则。

## 6. 环境与覆盖解析

解析顺序：平台默认主题 → 产品品牌/允许的偏好 → 明确作用域的局部变体 → 系统外观与辅助功能适配。最后一层是必须满足的显示约束，不是可被产品覆盖关闭的选项。

- theme / placement / size 等通过 SwiftUI Environment 向子树传播；按职责分型，不构造一个含所有业务状态的大配置对象。
- 自定义 Environment/FocusedValue 不存闭包，包装进 struct 也不能修复比较问题；回调走组件参数，系统 Action 沿用系统类型。默认值不反复分配服务/模型，高频业务数据不进入主题。
- Equatable 可作为优化路径，不是所有值类型 Environment 的必要条件；按实际读取与更新行为验证，不凭缺少协议判断性能失败。
- 独立 scene/window/NSHostingView 由产品显式装配环境，不从另一个窗口的全局单例猜测。
- 配置是值与策略，不持有服务、账号、路由、任务或文件授权。
- iOS 和 Mac 组件内部各自映射 tokens；页面不写平台判断去选择材质。
- 用户系统的减少透明度、增加对比度、字号和减少动态效果不能被“保持品牌”覆盖掉。

## 7. 同一视觉规则下的不同页面

| 决策 | 负责方 | 验收方式 |
|---|---|---|
| 字体、语义色、圆角、间距、状态反馈 | 平台主题和组件 | 改主题后同类控件一起变化，检查浅色、深色、对比度和减少动态效果 |
| 页面结构、信息顺序、分栏、操作位置 | 业务层 | 先看用户需要识别、比较还是编辑，再决定用网格、列表或表单 |
| 品牌与密度 | 应用入口 | 主窗、独立工具窗、弹层和托管视图传递相同偏好，局部视图不重新创建标准主题 |
| 专用几何与业务语义 | 业务层 | 保留二维码边长、设备比例、编辑器坐标和危险操作确认，避免为单个产品扩大全局主题 |

同一批应用按图标启动时可以用卡片网格，比较版本、包名时可以用表格。二者共用标题层级、搜索、操作样式和空状态。工具栏已有标题与搜索时直接组合内容区，避免为了套用整页模板重复导航和滚动。模板只在任务与交互结构匹配时使用。

## 8. 维护与校验

- 每个 token 记录用途、平台、默认来源、允许的覆盖、辅助功能和受影响组件；数字表与代码不各维护一份。
- 新增 token 前先查原生能力及已有语义；不得为一次页面的 1pt 特例污染全局规范。
- 默认主题改动需同时更新组件展示、视觉证据和变更说明；不能把影响全部产品的默认尺寸变更伪装成无影响修复。
- 检查仅针对组件管理的外观属性；图表坐标、画布、业务数据和测试常量不纳入“禁止所有数字”的粗暴扫描。
- 自动检查覆盖 API 类型、资源完整性、主题解析与有意义的状态结果；静态硬编码扫描作为辅助，不能代替视觉和行为验收。
- 自绘主题与所有关键控件组合分别验证对比、长文本、触点和系统设置。已规定的设计值仍须标记其视觉验收状态，不能把规范有默认值当作界面已经达标。

官方依据：[Color](https://developer.apple.com/design/human-interface-guidelines/color)、[Materials](https://developer.apple.com/design/human-interface-guidelines/materials)、[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)。
