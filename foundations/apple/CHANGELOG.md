# Changelog

Apple App Kit（统一公开仓库中的 Apple 产品）版本记录。
**已上线的 App 默认不升级。** 要不要 bump，只看本节：兼容性、破坏面、不升会少什么。不要靠读 diff。

当前远程：https://github.com/danweiyuancircle/dwy-ai-experience.git
发版 = 改本文件 + 打 **同号 git tag**（首个完整私有发布版本 `0.4.1`）。

## 版本规则

自 1.0.0 起按 SemVer 发布，破坏性变更升主版本，兼容新增功能升次版本，兼容修复升补丁版本。以下保留 0.x 的历史规则。

| 升 | 含义 | 已上线 App |
|----|------|------------|
| **patch**（0.2.0 → 0.2.1） | 只修 bug / 加文档，旧调用必须还能编、行为兼容 | 可不升 |
| **minor**（0.2.0 → 0.3.0） | 允许破坏 API 或持久化键 | **不要跟**，除非你主动要新能力并改完 App |
| **major**（1.0.0） | 公开稳定面；之后才按 SemVer 1.x 的 major=破坏 | — |

`Package.swift` 写 `from: "0.2.0"` 在 0.x 里等于 `>=0.2.0 <0.3.0`。`Package.resolved` 钉死具体 revision。
禁止 `path:` 本地源码，禁止 `branch: main`。

每一节必须有 **兼容性** 四行，缺一行不准打 tag。

每次更新版本、Changelog 或创建/发布语义化 tag 前，必须对照上一发布 tag 检查 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 与受影响的平台引用资料。版本条目记录“Skill 同步检查”及更新路径；无需更新时写明具体依据。需要同步的内容必须进入同一个新 tag，不能把源码变更视为 Skill 已同步。详细要求见根 `AGENTS.md`。

当前工作区目录为 `foundations/apple/`；下面历史版本中的旧目录与迁移事件保留发布时原文，不将历史 `ios/` 目标改写为新目录。

---

## 5.4.0 - 2026-12-31

EMacKit 新增 EFileBrowser 独立文件浏览器和可写的 MacBusinessGallery 示例。目录与扁平清单共用选择、搜索、排序、文件操作和 Finder 拖放，具体读写、授权与传输由宿主提供。

### 兼容性

- 源码兼容 5.3.0，既有接口和默认交互不变。
- 接入新场景时，每个会话提供稳定的 EFileBrowserProvider 实例，按支持范围设置 EFileCapabilities。未提供的操作不显示。
- 最低系统、包依赖和权限声明不变。宿主继续负责访问范围、同名冲突、操作确认和传输期间的权限复核。
- 需要 macOS 文件浏览场景的项目建议升级。iOS 无新增文件浏览器接口。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，补充 5.4.0 接口与能力边界。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`，补充目录、授权清单及 Finder 拖放的接入规则。

## 5.3.0 - 2026-12-31

区分警告文字、徽标和标签背景。EBadge 的警告数字按填充色亮度选择黑白前景，ETag 的警告文字搭配独立背景。

### 兼容性

- 源码兼容 5.2.0，新增 warningFill 和 warningSurface，原有 warning 用于文字和图标。
- 使用默认主题的应用无需改调用，警告色会随升级变化。自定义主题若需覆盖警告徽标及标签背景，应分别设置新属性。
- 最低系统、权限、依赖和业务状态不变。
- 需要统一警告色的应用建议升级，其他应用可跳过。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，同步警告色使用约定。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`，同步警告色使用约定。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`，同步警告色使用约定。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`，同步警告色使用约定。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`，同步警告色使用约定。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`，同步警告色使用约定。

## 5.2.0 - 2026-12-31

双端新增专业版按钮、列表、工具卡片、图标和原生菜单的锁标，按主题适配前景色。Mac 付费页将订阅说明放入月付和年付选项，查看说明不切换套餐。两端 Playground 增加锁标示例、页面布局及组件组合指南。

### 兼容性

- 源码兼容 5.1.3 的普通调用。新增 EProActionButton 和 eProLock，EAction 的 lockedHint 默认为 nil。引用 EAction.init 函数值的调用方需用闭包适配新增参数。
- 已有同名自建按钮的应用应移除本地定义，继续由业务层控制权限和购买后的动作。
- 最低系统、权限、依赖和购买生命周期不变，原生菜单受限时使用唯一图标位展示锁。
- 需要操作锁标或 Mac 订阅说明布局的应用建议升级。仅使用无关控件的应用可以跳过。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`，同步接入指引和验收规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/SKILL.md`，同步页面组合指引，锁标不影响并发或语言规则。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/references/conventions.md`，同步页面组合指引，锁标不影响并发或语言规则。

## 5.1.3 - 2026-12-30

修复 macOS 窗口工具栏显示徽标时图标向左下方偏移的问题。数字和圆点叠在图标右上角，数量变化时图标与相邻按钮保持原位。

### 兼容性

- 兼容 5.1.2，公开接口和调用方式不变。工具栏中的 EBadge 在徽标隐藏时也保留对称间距。内容区及 iOS 布局不变。
- 最低系统、依赖、权限和生命周期不变。未使用 macOS 工具栏徽标的应用可跳过本次升级。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`，说明工具栏的固定间距与徽标叠加行为。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`，仅同步版本索引。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`，仅同步版本索引。
Skill 同步检查：dwy-swift 无需更新，Swift 语言、并发及包接入规则无变化。

## 5.1.2 - 2026-12-29

修复 macOS 弹窗标题栏中复制、分享等操作因误用窗口工具栏样式而失去悬停反馈、点击区域缩小的问题。Mac Playground 的 ESheet 示例可对照复制与关闭按钮的正常和禁用状态。

### 兼容性

- 向后兼容 5.1.1，公开接口和调用方式不变。
- macOS 的 ESheet 和 EBusinessSheetHeader 标题栏统一控制图标按钮尺寸与反馈。此前在插槽内指定的 eControlPlacement 不再生效，可移除该覆盖。
- 普通内容区图标按钮获得键盘焦点时使用主题悬停底色。系统窗口工具栏、独立弹层正文及 iOS 控件保持各自的样式。
- 最低系统、工具链、依赖、权限和生命周期不变。未升级项目保留旧版图标反馈行为。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`，仅同步版本索引。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`，仅同步版本索引。
Skill 同步检查：dwy-swift 无需更新，Swift 语言、并发及包接入规则无变化。

## 5.1.1 - 2026-12-29

修复双端部分控件未跟随主题的问题。Playground 增加同一主题下卡片和列表的对照，开发指南明确页面组合与样式复用边界。

### 兼容性

- 向后兼容 5.1.0，公开接口和调用方式不变。
- macOS 的控件与分组优先使用主题圆角、间距和文字样式，使用自定义主题时复查密度与对齐。
- iOS 的卡片、输入、反馈与权限说明跟随主题，已有局部样式覆盖的页面应检查内边距和圆角。
- 最低系统、工具链、依赖、权限和生命周期不变。未升级项目继续使用原样式。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。

## 5.1.0 - 2026-12-28

macOS 新增 `EUnderlineTabs`，用于分段选择下的二级分类。Mac Playground 提供独立的中英文说明和可复制示例。

### 兼容性

- 向后兼容 5.0.0，无需迁移现有页面。
- Mac 可用 `selection` 和唯一的 `.tag` 接入，默认等宽，传 `layout: .content` 按内容宽度排列。
- 单项禁用使用 `.eSegmentDisabled()`。选中线跟随主题和减少动态效果设置。
- iOS 保留原有分段交互，部署版本、权限和外部依赖不变。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。

## 5.0.0 - 2026-12-27

- Mac 管理页支持自滚动正文 `.fill`、可换行工具和固定 `footer`。`ECardGrid` 开放最小列宽，`ECardItem` 支持自定义文字和原图样式。编辑与状态页支持内容宽度配置。Mac Playground 增加九个页面模板。

- macOS 新增 `EManagementPage`、`EEditorPage` 和 `EStateView.page()`。管理页支持自适应卡片网格及分组列表，编辑页固定底部操作区。四类页面的选型和示例见 [Mac 设计规范](Docs/MACOS_DESIGN_SYSTEM.md)。

- 双端新增右上角数字与圆点 `EBadge`，移除 `eToolbarBadge`。`EStatusBadge` 替换为 `ETag`，默认不附图标。`EStatusTone` 增加 `.primary`，穷举匹配需要更新。

统一双端分段选择与组件命名。此版本有破坏性变更，见[迁移说明](Docs/MIGRATION.md)。

### 兼容性

- EChoicePicker 和 EChoicePresentation 移除。分段使用 ESegmented，保留 selection 绑定与 .tag。radioGroup 和 inline 不再提供。
- macOS 分段默认高 36 pt，iOS 使用胶囊形分段，点击高度至少 44 pt。选中背景由组件执行滑动动画。
- EInputView 与 ETextField 统一为 EInput，ETextFieldType 改为 EInputType。EProgressView、EShareLink 和 ETabBar 依次改为 EProgress、EShareButton 和 ETabs。
- 功能图标改用 EIcon("名称")，普通图片用 EImage。原生图片参数使用 Image(lucide:)。EButton 等图文组件保留 systemImage 参数，继续传 Lucide 名称。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。
Skill 同步检查：dwy-swift 无需更新，语言版本、并发约束及包依赖方式未变化。

## 4.1.0 - 2026-12-24

macOS 统一弹窗、标签、分段控件和选择列表。两端 Playground 的组件目录版本同步至 4.1.0。

### 兼容性

- 保留 4.0.0 的接口。ETabBar 新增宿主管理增删请求的初始化器，原有绑定数组模式不变。
- 弹窗标题栏操作和标签默认高 32 pt。固定高度弹窗需复核正文空间。分段控件按主题使用原生尺寸档，可用 actionControlSize 覆盖。
- 新增 EItemGroup 和单操作 EItemRow。EImage 支持解码图片、原生菜单着色和 Apple 登录品牌标志。
- iOS 控件行为、最低系统、依赖、权限与数据存储不变。3.x 升级仍需先完成 4.0.0 迁移。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：dwy-ios 无需更新，移动端仅同步 Playground 目录版本，未变更控件接口或行为。
Skill 同步检查：dwy-swift 无需更新，语言、并发和包依赖规则均未变化。

## 4.0.0 - 2026-12-24

统一 macOS、iOS 下拉与设置项。升级前对照 [迁移说明](Docs/MIGRATION.md) 同步调整调用、测试与示例。

### 兼容性

- 破坏性变更。EMenu、EMenuItem 迁移为 EDropdown、EAction。EPicker 菜单模式改用 EDropdownOption 列表，常显模式使用 EChoicePicker。
- EBusinessSettingsGroup 与旧设置行初始化器改用 ESettingsGroup、ESettingsRow 语义工厂。分组根据可见行添加分隔线。
- iOS EThemePickerView、ELanguagePickerView 改用 ESettingsRow.picker，绑定现有外观与语言设置。自定义尾部控件保留自己的辅助功能名称。
- 继续支持原系统版本。单选和多选由调用方绑定，保持现有持久化键，不新增权限和依赖。锁定 3.x 的项目可暂缓升级。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：dwy-swift 无需更新，Swift 语言版本、并发规则及包依赖方式均未变化。

## 3.1.0 - 2026-12-24

两端通过 `EControlTheme.size.action` 统一内容区控件高度。自绘文字、图标、分隔线、反馈层和 Playground 使用主题配色。新增常见硬编码颜色检查。

### 兼容性

- macOS 普通输入框默认从 30 pt 调整到 36 pt。需要旧尺寸时设 `fieldHeight = 30`。工具按钮、设置行和菜单式选择器跟随操作高度。
- macOS 初始化器的 fieldHeight 和 searchHeight 参数改为可选，省略时继承主题。直接传数值仍可用，引用初始化器函数类型的项目需检查签名。
- iOS 保留 44 pt 下限，单独指定过的输入和搜索高度继续生效。分组圆角默认跟随卡片。升级后复核自定义主题和紧凑布局。
- 不改变最低系统、依赖、权限、持久化和业务流程。系统材质、焦点反馈及第三方品牌色维持原生或品牌样式。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：dwy-swift 无需更新，Swift 语言版本、并发规则及包依赖方式均未变化。

## 3.0.2 - 2026-12-24

修复 macOS 内容区文字和图文 EMenu 的触发器比同排 EButton 矮的问题。

### 兼容性

- 内容区菜单和次要按钮共用主题高度、圆角、背景和按下反馈，默认最小高度为 36 pt。
- 展开仍使用系统 Menu。纯图标、工具栏、拆分菜单和 EPicker 保留原有行为。
- 移除业务侧为补偿高度差设置的固定圆角或高度，复核紧凑布局。
- iOS 只更新 Playground 版本。公开签名、依赖、权限和最低系统版本不变。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。
Skill 同步检查：dwy-ios 无需更新，仅调整组件目录的展示版本和内置指南，iOS 接入行为不变。

## 3.0.1 - 2026-12-24

为曾缓存旧 3.0.0 标签（837fd08c）的客户端提供新版本号，统一 Playground 版本和接入指南。此次 3.0.0 的远端目标为 5c9f5d6a。

### 兼容性

- 从 2.0.1 或旧操作栏版本升级，先按下节迁移 Lucide 图标和主题。
- 从 5c9f5d6a 升级，组件代码和公开 API 不变。
- SwiftPM 精确锁定 3.0.1，核对 Package.resolved 及 checkout 的提交与远端标签一致。
- 最低系统、依赖、权限和持久化配置保持不变。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/SKILL.md`。

## 3.0.0 - 2026-12-24

双端使用内置 Lucide SVG 和新版明暗配色，macOS 提供 ETabBar 与组件概览，iOS 主题页新增交互示例。

### 兼容性

- 破坏性变更：macOS 与 iOS 自有功能图标统一使用 Lucide SVG。升级前将 E 组件的 systemImage、systemName、fallbackSymbol 等值改为已收录的 Lucide 名称（如 checkmark → check）。原生控件自绘标记、应用图片与品牌标识不变。详见 [图标迁移](Docs/DESIGN_CONFIGURATION.md)。

- macOS 普通内容按钮最小高度 36 pt，默认图标 16 pt，控件和卡片圆角为 9 / 12 pt。升级后检查固定高度容器。工具栏和浮动按钮保留原生外观。
- iOS 默认控件触控区域保持至少 44 pt，图标 20 pt，控件和卡片圆角保持 12 / 16 pt。检查自定义背景和深色下的危险操作。
- SwiftPM 产品、最低系统、权限和初始化方式不变。纯逻辑模块不依赖图标库。仍传旧图标名的应用应留在 2.0.1 直至完成迁移。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/SKILL.md`。

## 2.0.1 - 2026-12-23

macOS 页内操作栏可使用原生无边框次要按钮。普通内容按钮圆角跟随主题，Playground 新增操作栏场景和图文操作示例。同步双端工程分层文档和检查。

### 兼容性

- 本次按维护者指定的补丁版本发布。macOS 的 `EControlPlacement` 新增 `.contentToolbar`，穷举该枚举的 switch 必须补齐此分支，否则无法编译。
- 在页内常驻操作组设置 `.eControlPlacement(.contentToolbar)`，窗口工具栏保留 `.toolbar`，浮动操作保留 `.floating`。
- 常规内容按钮使用主题 fieldRadius，后台业务状态仍由宿主提供。主操作跟随 accent，危险操作沿用 danger。
- iOS 接口、公开产品、初始化、权限、配置、最低系统和工具链均不变。没有页内操作栏需求的应用可继续使用 2.0.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`，说明场景选择与迁移。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`，同步平台分层约定。
Skill 同步检查：dwy-swift 无需更新，Swift 语言、工具链和通用调用约定不变，枚举迁移由 macOS 接入指南覆盖。

## 2.0.0 - 2026-12-23

iOS 统一权限入口，Google 登录并入平台 Kit。macOS 窗口工具栏的数字角标最小尺寸由 15 × 15 pt 调整为 16 × 16 pt，按钮、图标、间距与窗口工具栏样式不变。原生设置窗口可以省略 `onClose`，由系统关闭。

### 兼容性

- 破坏性变更。iOS 将 15 个单项权限产品、通知和设置跳转统一到 `EIOSPermission`。`ELocationPermission()` 改用 `EPermissions.location`。升级时核对应用实际链接的权限、用途说明和能力配置。
- 移除 `ESocialSignInGoogle`，从 `EIosKit` 或 `EMacKit` 初始化登录提供者，使用原生控制器或窗口。`ESharedKit` 现在依赖 GoogleSignIn，既有回调配置仍由宿主维护。
- 源码迁至 `foundations/apple/packages/`，示例迁至各自的 `eplayground/Hosts/`，移除旧工程生成模板。脚本及接入方式见 `foundations/apple/Docs/MIGRATION.md`。
- 最低系统仍为 iOS 26 和 macOS 26（Apple Silicon）。尚未迁移的应用可继续锁定原版本，升级时同步修改产品、导入和锁文件。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`，说明权限、登录和设置入口变化。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`，同步两端模块和项目接入约束。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/references/layering.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/scripts/check-architecture.py`，同步工程目录和分层检查。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift/references/conventions.md`，接入时按实际锁定版本核对接口，语言和工具链要求未变。

## 1.0.0 - 2026-12-22

平台工具和 UI 合并为单一平台入口。两端各自维护设计、交互、动效和无障碍，ESharedKit 只提供逻辑。迁移清单见 `foundations/apple/Docs/MIGRATION.md`。

### 兼容性

- 破坏性变更。将 ESharedCore 替换为 ESharedKit，EIOSCore 和 EIOSUI 合并为 EIosKit，EMacCore 和 EMacUI 合并为 EMacKit，移除 EDesignCore 引用。
- 将 EIOSPermissions、EMacPermissions 改为 EPermissions，EMacGlobalHotkey 改为 EGlobalHotkey。旧名称不提供别名。
- iOS 隐私权限继续逐项链接，ESync 和 ESocialSignInGoogle 保持可选。最低系统仍为 iOS 26 和 macOS 26（Apple Silicon）。
- 更新产品依赖、导入、类型名和版本锁后再升级。尚未迁移的应用可留在 0.45.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`，说明三个主入口、权限扩展与平台边界。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md` 及各端设计参考，分别使用 EIosKit 和 EMacKit。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/references/layering.md`，明确共享逻辑与平台 UI 的依赖方向。
Skill 同步检查：dwy-swift 无需更新，Swift 语言、并发规则和工具链要求未变，指南未引用被移除的产品或类型。

## 0.45.0 - 2026-12-22

- macOS 关于页自动展示应用图标、名称和版本。设置中的诊断日志可点击整行打开系统分享面板。

### 兼容性

- `EBusinessAboutSettings` 原调用可继续使用。升级后移除宿主自行绘制的应用图标和名称，避免重复。
- `EFileActions.logs(appName:)` 默认保留分享按钮。设置页传入 `settingsTitle` 和可选的 `detail`，直接作为一行使用。打包、取消及错误处理沿用原流程。
- iOS 和 iPadOS 无需修改。最低系统版本、权限、依赖、存储及日志轮换方式不变。
- 需要新布局的应用升级至 0.45.0，示例见 `foundations/apple/Docs/Mac-Business-Kit.md`。其余应用可保留 0.44.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，说明整行分享和关于页迁移。
Skill 同步检查：dwy-macos 无需更新，平台接入流程与系统权限不变，组件用法由 dwy-apple-appkit 维护。

## 0.44.0 - 2026-12-22

- EMacUI 新增窗口工具栏操作组和角标。常规宽度共用系统玻璃背景，窄窗口保留主操作并将辅助操作收入更多菜单。Mac 组件库提供独立预览窗口。
- Apple 源码迁至 `foundations/apple/`，修复模板、验证脚本与离线指南的目录定位。保留 Apple 登录挑战接口原路径。

### 兼容性

- macOS 新增 `eWindowToolbarActions` 与 `eToolbarBadge`，原调用仍可用。迁移时移除操作组内的独立背景和手绘角标。
- iOS 和 iPadOS 无需调整业务调用，SwiftPM 仍从仓库根加载。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，依赖、权限及存储格式不变。
- 使用新工具栏的应用升级至 0.44.0，参见 `foundations/apple/Docs/MACOS_DESIGN_SYSTEM.md`。其余应用可保留 0.43.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 及其 `references/ui.md`，补充窗口操作组、角标与窄窗口示例。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md` 的原生工具栏接入规则。
Skill 同步检查：dwy-ios 无需更新，窗口操作组仅提供给 macOS。
Skill 同步检查：dwy-swift 无需更新，根目录包入口、工具链和并发要求未变。

## 0.43.0 - 2026-12-19

- EMacUI 和 EIOSUI 统一使用 `EFeedbackCenter(contacts:)`。应用按顺序注入渠道，组件负责写邮件、打开链接、复制和操作反馈。空数组隐藏入口，邮件不自动附带日志。
- macOS 诊断导出改为单个分享按钮。ZIP 包含应用日志和 `diagnostics.json`，记录应用名称、版本、构建号、系统版本及硬件环境。用户在系统分享面板选择目标或取消。

### 兼容性

- macOS 有破坏性变更。将 `EFeedbackContacts` 替换为 `EFeedbackCenter(contacts:)`，移除旧的 `onCopy` 和 `onOpen` 回调，组件统一处理操作反馈。显式声明 `EBusinessHelpSettings<Extra, Feedback>` 时改为 `EBusinessHelpSettings<Extra>`。将 `EBusinessHelpSettings` 的 `feedback`、`showFeedback`、`feedbackOptions` 改为 `contacts`。诊断分享从 `EFileActions.logs(fileNamePrefix:)` 迁移至 `EFileActions.logs(appName:)`，使用应用专属日志目录。
- iOS 和 iPadOS 新增反馈组件，原有调用无需修改。iPhone 使用 sheet，iPad 与 macOS 使用 popover。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，工具链、外部依赖、权限和持久化格式不变。EDesignCore 新增反馈图标和本地化资源。
- 使用新反馈或诊断分享的应用升级至 0.43.0，迁移示例见 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 和 `foundations/apple/Docs/Mac-Business-Kit.md`。暂不迁移的应用可保留 0.42.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，覆盖反馈配置、按需打开链接和诊断分享迁移。
Skill 同步检查：dwy-macos 无需更新，平台指南未引用旧反馈与诊断接口，窗口和授权流程未变。
Skill 同步检查：dwy-ios 无需更新，平台指南未定义反馈入口，应用初始化和权限配置未变。
Skill 同步检查：dwy-swift 无需更新，未改变工具链、并发接入规则或 SwiftPM 依赖声明方式。

## 0.42.0 - 2026-12-19

- EMacUI 和 EIOSUI 的标准浅色主题改用冷白配色。macOS 主区为白色，设置侧栏保留系统材质并叠加浅冷灰。iOS 表单采用浅冷灰背景与白色卡片。两端不透明主按钮使用 `#076BE3` 配白字。
- macOS Playground 工作区侧栏按内容确定最小宽度，避免设备筛选名称换行，选中行计数改用正文色。

### 兼容性

- macOS 公开接口不变。依赖旧版底色、系统蓝或截图基线的应用需复核浅色外观。
- iOS 与 iPadOS 公开接口不变。普通深色、增强对比度和自定义主题入口保留。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，工具链、依赖、初始化、权限与存储均不变。
- 需要冷白主题的应用将 AppleAppKit 更新到 0.42.0，无需迁移调用。暂不调整外观的应用可保留 0.41.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md`。
Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/appearance.md`。
Skill 同步检查：dwy-swift 无需更新，本版不涉及 Swift 语言、并发、工具链或共享接口变化。

## 0.41.0 - 2026-12-18

- macOS 反馈渠道支持应用图片、按需生成链接和复制成功回调。关闭界面会取消等待中的链接操作。
- macOS 自定义分享可通过 `EPreparedExportFile.prepare(_:fileName:)` 独立暂存同名数据。使用结束后调用 `cleanUp()`，不会删除借用的文件。

### 兼容性

- macOS 破坏性变更。将 `EFeedbackContact` 的 `systemImage: name` 改为 `image: Image(systemName: name)`，完整匹配 Action 的代码须处理 `.openOnDemand`。
- iOS 与 iPadOS 接口不变。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限、存储与产品依赖不变。
- 需要上述能力的应用更新到 0.41.0 并迁移调用，其他应用可保留 0.40.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。平台引用资料未单独声明反馈及导出接口。

## 0.40.0 - 2026-12-18

- macOS 文本复制返回实际写入结果。复制按钮仅在成功时显示对勾和播报确认，支持通过 `onFailure` 处理失败。
- 双端新增 `ETab`，用于在 `ETabView` 中声明系统标签项。
- `ESharedCore` 新增 `ERotatingTextFile`，支持独立轮转原文日志。须使用专用目录，同名加任意扩展名的文件都会参与轮转。文件写入失败时记录错误，避免应用日志因强制写入而崩溃。

### 兼容性

- macOS 的 `EPasteboard.copy(_:to:)` 默认写入系统剪贴板，普通调用可忽略返回值。将旧函数作为回调传递时改用闭包并处理 Bool 结果。
- iOS 的剪贴板与复制按钮接口不变。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限、存储与产品依赖不变。
- 需要确认复制结果的应用升级后可删除本地文本写入逻辑，其他应用可保留 0.39.0。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。平台引用资料没有另行声明复制返回值。

## 0.39.0 - 2026-12-18

- macOS 和 iOS 支持从场景根注入主题与小、标准、大三档字号，默认使用系统蓝。iOS 保留系统辅助字号，macOS 独立窗口可复用应用偏好与基础主题。
- macOS 侧栏搜索使用 `.searchable`，行内搜索使用 `ESearchField`。普通输入与密码输入支持可选清空按钮。下拉选择和多级命令使用系统菜单，复杂状态栏面板继续使用组合布局。
- macOS Playground 将基础组件和业务组件分开展示，补充强调色预览、搜索、多级菜单与进度示例。

### 兼容性

- macOS 有破坏性变更。将 `ETextField` 改为 `EInputView`，输入类型改用 `EInputType.text` 或 `.password`，搜索单独用 `ESearchField`。`ELoading` 和 `EProgress` 合并为 `EProgressView`，对应修饰符统一为 `.eProgressView`，作用域改为 `EProgressScope`。
- macOS 的 `EIcon`、`EShareButton`、`EStatusMenu` 分别改为 `EImage`、`EShareLink`、`EMenuBarExtra`。原 `EPalette`、`ETypeScale`、`ESpace`、`ERadius` 改读环境中的 `eControlTheme`。旧字号 `.extraLarge` 改为 `.large`，原有偏好自动按大号读取。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，产品、权限与工具链要求不变。iOS 保留原输入和进度组件名称。
- 已上线应用可继续锁定 0.38.x。需要新主题、原生搜索或统一进度接口时，按 `foundations/apple/Docs/MAC_CONTROLS.md` 与 `foundations/apple/Docs/Mac-Shared-Compositions.md` 迁移并验证后升级。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios/references/design-system.md`。Swift 通用接入方式不变。

## 0.38.2 - 2026-12-17

- macOS 通用设置为「外观」「语言」「字号」补齐系统图标，使标题与同组带图标的设置行对齐。

### 兼容性

- `EBusinessGeneralSettings` 的公开接口和调用方式不变。
- 设置的持久化键、保存逻辑和已有数据不变。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方升级依赖即可。旧版缺少上述三个图标，iOS 显示不变。

Skill 同步检查：无需更新。仅补齐 macOS 内置设置行的图标，产品、初始化、生命周期、配置、工具链、迁移说明及示例和文档路径均不变。

## 0.38.1 - 2026-12-17

- 修复 macOS 弹窗标题栏关闭按钮等普通纯图标操作常驻灰底的问题。默认透明，悬停时显示中性灰底。

### 兼容性

- 公开 API 不变，原生系统工具栏、主操作和浮动按钮样式不变。
- 持久化键、交易存储和试用数据不变。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方升级依赖即可，无需修改调用。停留在 0.38.0 的应用仍会看到弹窗图标灰底。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md` 中的 macOS 样式说明。iOS 行为不变。

## 0.38.0 - 2026-12-16

- macOS 文字和图文 `EButton` 默认使用系统次要操作样式。破坏性变更：macOS 移除 `EButtonEmphasis.plain`，原调用删除 `emphasis: .plain` 即可。内容区普通纯图标按钮和纯图标菜单默认透明，悬停显示中性灰底。可点击卡片和设置行保留完整命中区域，悬停和按下反馈交给系统。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md` 以及 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md 和 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md。iOS 行为不变。

## 0.37.0 - 2026-12-16

- 通过 EPurchaseConfiguration 配置买断和可选月付、年付。统一商品加载、购买、恢复、续订、到期和退款处理，隔离单笔验签失败。
- Debug 一键解锁按终身买断展示，关闭后恢复真实权益。macOS 开发者选项支持仅展示业务控件，iOS 增加同一开关行。

### 兼容性

- 新增配置式购买服务和 EPurchaseAccess。购买已持有的同一商品保持幂等，调试解锁时购买与恢复抛出 StoreError.developerMode，穷举错误的调用方需补充分支。
- 继续使用 debug.unlockAll，仅 Debug 读取。真实交易与试用存储格式不变。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 应用根持有一个购买服务，付费页绑定 EPurchaseStore。扩展只同步已验签商品和期限，试用规则由宿主提供。

Skill 同步检查：相对 0.36.0 已更新 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md 和 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md，补充购买服务接入、开发者选项与扩展同步约束。

## 0.36.0 - 2026-12-16

- macOS 设置分组的操作行与只读行左对齐。长说明在箭头左侧换行，悬停和点击覆盖整行高度。
- iOS 正文文字按钮的最小宽度为 80 pt。两端自绘描边统一使用主题宽度，默认 1 pt。

### 兼容性

- 设置行公开接口不变。升级后复查自定义主题描边与紧凑按钮布局，移除业务侧为设置行额外添加的偏移。
- 持久化格式和业务存储不变。
- iOS、iPadOS 最低版本提高至 26.0，macOS 仍为 26.0（Apple Silicon），权限不变。
- 升级前对齐应用、扩展、测试宿主及本地包的系统基线。需要支持旧版 iOS 的应用保留 0.35.0。

Skill 同步检查：相对 0.35.0 已更新 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md 和 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md 中的系统基线与描边规范。设置行沿用既有接口和调用方式，无需新增迁移规则。

## 0.35.0 - 2026-12-16

- 双端 `ESheet` 可传 `task: ESheetTask?`。加载时可显示进度、取消，失败时可关闭或重试。宿主取消后立即退出等待，成功后清空任务展示业务内容。iOS 可通过 `dismissIdentifier` 保留关闭入口的辅助功能标识。
- iOS 支持 `ECard(action:)`。正文卡保持实色，仅显式悬浮的可点击卡片在 iOS 26 及以上且允许透明时使用交互玻璃。

### 兼容性

- 既有弹框和静态卡片调用无需迁移，任务回调与结果由调用方持有。
- 持久化格式和业务存储不变。
- 最低 iOS 18、macOS 26（Apple Silicon），权限不变。
- 不使用新入口的应用可继续锁定旧版。采用整卡操作时移除外层按钮，含独立控件的卡片仍使用静态入口。

Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`。Swift 通用规则和工具链要求不变。

## 0.34.0 - 2026-12-15

- macOS 的 `ESheet` 支持 `.scroll`、`.center`、`.fill` 正文布局，工具栏和底栏可省略。宿主给定稳定尺寸后，内容切换和滚动不移动标题和操作。
- 破坏性变更：`ESheet` 和 `EBusinessSheetHeader` 增加 Toolbar 泛型。显式类型改为推断，或在 Content 和 Footer 之间补 Toolbar，无工具栏时使用 EmptyView。普通表单调用保持默认滚动。iOS 无变化。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`。iOS 和 Swift 通用开发规则不变。

## 0.33.3 - 2026-12-15

- macOS 和 iOS 的文字菜单、下拉单选均显示单向下箭头。选中值按选项的 tag 读取，原生 Picker 继续处理勾选、禁用与选择。分段、单选按钮组、内联选择、纯图标菜单不变。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md`。Swift 调用方式不变。

### 兼容性

- 源码兼容 0.33.2，保留 `EPicker` 和 `EMenu` 的公开接口。
- 持久化格式和业务存储不变。
- 最低 iOS 18、macOS 26（Apple Silicon），权限不变。
- 按既有约定为每个选项提供类型匹配的 tag。iOS 自定义复合菜单标签仍自行决定箭头位置。

## 0.33.2 - 2026-12-15

- 修复 macOS 通用设置中外观、语言、字号缺少下拉箭头的问题。文字菜单和自定义选中值使用系统菜单指示器，长标签限宽仅作用于文字。纯图标菜单与带主操作的菜单保持原样。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md` 的双端菜单说明。Swift 使用方式不变。

### 兼容性

- 源码兼容 0.33.1，保留 `EPicker` 和 `EMenu` 的公开接口。
- 持久化格式和业务存储不变。
- 最低 iOS 18、macOS 26（Apple Silicon），权限不变。
- 应用升级后无需迁移。自定义文字触发器使用原生菜单外观，已有手绘箭头的调用方应去掉重复指示器。

## 0.33.1 - 2026-12-15

- 新增本机验证入口。发布前在 Apple Silicon 和完整 Xcode 环境依次运行 `foundations/apple/scripts/verify-macos.sh`、`foundations/apple/scripts/verify-ios.sh`，覆盖模板、Swift 测试、macOS arm64 和 iOS 模拟器与真机 SDK 编译。
- Skill 同步检查：无需更新。对照 0.33.0 核对 Apple 组件选型、Swift、macOS 与 iOS 开发指引，本次仅调整维护者的编译流程和验证文档，消费端 API 与组件选型不变。

### 兼容性

- 源码兼容 0.33.0，EMacUI 继续提供 `ECard(action:)`，静态卡片调用不变。
- 持久化格式和业务存储不变。
- 最低 iOS 18、macOS 26（Apple Silicon），权限不变。
- 已接入 0.33.0 的应用无需改代码。仍在 0.32.0 的应用按下节完成破坏性迁移。

## 0.33.0 - 2026-12-15

### Apple UI 双端入口统一

- 本地验证通过 91 项 EMacUI 和 18 项 EMacPlayground 测试。卡片渲染测试覆盖选中态中心与两侧、静态和可点击卡片尺寸。未做真实鼠标悬停验收。

- macOS 新增 `ECard(action:)`，整卡点击共用普通按钮反馈，消除悬停色仅露在两侧的问题。静态卡片用法不变。迁移说明已同步至 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`。

- 普通操作默认透明。文字、图文和纯图标统一用 `EButton`，传 `systemImage` 和 `iconOnly: true` 仅显示图标，展开命令用 `EMenu`。绑定选值用 `EPicker`，系统工具栏继续用 `EToolbarIconItem`。macOS 保留拆分菜单的系统箭头及独立命中区。持续选中使用 `.eActionSelected(_:)`。
- 关闭、帮助、复制、分享、搜索清除和弹出内容触发器共用普通操作反馈。主、次表单按钮分别显式指定 `.primary` 和 `.secondary`，危险操作传 `role: .destructive`。
- Skill 同步检查覆盖 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/appearance.md`，另核对 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md`。

### 破坏性迁移

当前源码不提供旧入口或兼容别名。接入项目升级时自行迁移，双端示例见 `foundations/apple/Docs/UI_FOUNDATION_IMPLEMENTATION.md`。`foundations/apple/Templates/` 由 `foundations/apple/scripts/new_app.py` 固定使用已发布的 0.28.0，升级该版本时同步迁移模板和 `foundations/apple/Tests/test_templates.py`。

| 已移除或改变的入口 | 新用法 |
|---|---|
| ETextInput、ESecureInput、ESecureField、ESearchField、EFieldShell | ETextField 提供 type、axis、leading、trailing，密码和搜索分别传 .password 和 .search |
| ESwitch、ECheckbox、EGroupedForm | EToggle，macOS 勾选框传 style: .checkbox。分组表单用 EForm(style: .grouped) |
| EBusinessInfoRow、EBusinessToggleRow、EBusinessMenuRow、EBusinessNavRow | ESettingsRow 的 value、isOn、control、action。iOS 自定义尾部槽 content 改为 control |
| Mac EContentPhase 和 EContentState 视图、iOS EStateView(state:) | 状态为 EContentState，显示用 EStateView(.empty, title: ...) |
| EProgressView、ETaskProgress、EProgressPanelContent、EBlockingProgressOverlay、带 progress 的 .eLoading | 等待用 ELoading 或 .eLoading，任务用 EProgress 或 .eProgress，传入 0...1 的 Double。自定义总量先换算比例。取消用 onCancel，其他操作用 actions |
| EProgressFraction、抛错的 EProgressValue(fraction:) | 可失败的 EProgressValue(_:) 和 fraction 属性 |
| iOS EAlert、EConfirm、双端 EErrorAlert、.eSystemAlert、.eSystemSheet | .eAlert、.eAlert(_:error:dismissTitle:)、.eSheet。macOS 的 AppKit EAlert 保留 |
| ESystemButton、ESystemMenu | 内容操作用 EButton、EMenu，原生菜单项或系统动作槽直接使用 SwiftUI 控件 |
| Playground 的 switch、task-progress、content-state 和被合并的独立样例 | toggle、progress、state-view，输入变体归入 text-field，确认和错误归入 alert |

### 兼容性

- 源码为破坏性变更。双端 `EIconAction` 改为 `EButton("刷新", systemImage: "arrow.clockwise", iconOnly: true) { }`，没有独立图标按钮类型，`ECopyAction` 改为 `ECopyButton`。移除 `EIconActionStyle` 和 `.eIconActionStyle`。iOS 的 `.tertiary` 改为 `.plain`，自定义图片改用 `EButton(Text("刷新"), iconOnly: true, action: refresh) { image }`。按钮和分享默认从 secondary 改为 plain。
- 业务存储不变。Playground 独立图标按钮示例已并入按钮页，旧的 icon-action 入口移除。
- 系统最低 iOS 18、macOS 26，权限不变。
- 升级时将 macOS 业务组件及关联模型的 `EMac` 前缀改为 `E`，覆盖 BusinessSheetHeader、FileActions、FileExportSource、FeedbackContact、FeedbackContacts、HelpCenter、HelpTopic、PaywallConfiguration、PaywallFeature、PaywallPlan 和 PaywallView。修饰器 `.eMacPaywall` 改为 `.ePaywall`。模块名保留。脚手架仍固定旧版，升级版本时同步迁移购买模板和 iOS 设置模板。

## 0.32.0 - 2026-12-13

- iOS 和 macOS 统一使用 EToastCenter 和 EToast。普通、成功、警告、错误四种状态支持自定义 SF Symbol，默认两秒消失，连续消息相互替换。iOS 单行使用胶囊，macOS 使用标准磨砂。持续信息与操作留在页面。
- 两端新增 ELoading 行内和局部加载。macOS 通过 `scope: .window` 显示窗口任务，支持确定进度和取消。
- iOS 默认使用系统蓝和自动材质，调整圆形图标按钮、字段与菜单。iOS Playground 增加场景、离线指南、预览设置和图标，修复键盘示例编译。两端同步更新交互示例与文档。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/appearance.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`。

### 兼容性

- 源码：破坏性变更。移除 ENotice、ENoticeHost、ENoticeCenter、EInlineNotice 及旧 Toast 入口。用 `@State private var toast = EToastCenter()` 持有状态，根视图挂载 `.eToast(toast)`，调用 `toast.show("已复制")`。macOS 的 EStatusTone.failure 改为 .error。ELoadingSheet 和 .eLoadingSheet 改用 ELoading 和 `.eLoading(isLoading, title: title, scope: .window)`。
- 数据：无业务持久化格式变更。
- 系统：最低 iOS 18、macOS 26，工具链与权限要求不变。
- 升级：接入项目先迁移提示、加载和旧 Playground 页面引用。穷举 EControlPlacement 时补充 .automatic，密集操作区可指定 .content。已有弹窗直接嵌入 ELoading，避免重复弹窗。

## 0.31.0 - 2026-12-12

- macOS 新增 EHelpButton、ELoadingSheet 和 EStatusMenuRow。设置行可省略图标，子菜单默认立即展开，内容区图标按钮悬停保持透明。
- 标准主题跟随系统强调色，支持三档布局密度。macOS Playground 增加工作区预览、能力示例和离线指南。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`。重排动画仅在 macOS 调整，iOS 和 Swift 通用接入规则不变。

### 兼容性

- 源码：保留原有设置行调用，直接引用初始化器的代码需核对可选图标参数。
- 数据：无持久化变更。
- 系统：最低系统与工具链要求不变。
- 升级：核对品牌强调色、按钮悬停反馈、设置行对齐和菜单展开时机。

## 0.30.0 - 2026-12-09

- macOS 内容区图标操作默认静止透明，键盘聚焦、悬停和按下显示反馈。需要常驻底色时使用 `.bordered`。
- macOS 任务进度与操作纵向排列，取消按钮居中置于说明下方。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。

### 兼容性

- 源码：保留 inline 调用；穷举图标样式时需处理 bordered。
- 数据：无持久化变更。
- 系统：沿用上一版平台要求。
- 升级：检查内容区需要常驻底色的按钮和紧凑任务进度布局。

## 0.29.0 - 2026-12-09

- macOS 内容区辅助图标可选 `.eIconActionStyle(.inline)`，默认透明，悬停和按下反馈限定在当前按钮，命中范围和忙碌态沿用组件约定。Mac Playground 提供运行示例。
- 本标签同时包含上一版以来已合入的双端 Popover、Mac 状态菜单布局、设置面板示例和系统按钮外观更新。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md` 中的图标操作场景。

### 兼容性

- 源码：行内样式为可选 API，现有图标按钮调用继续编译。
- 数据：不涉及持久化格式迁移。
- 系统：沿用上一版平台要求。
- 升级：需要行内操作或新增组件时升级；内容区普通按钮采用系统默认外观，升级后核对主次操作的显示。

## 0.28.0 - 2026-12-06

- 自有工具和视图统一使用 E 前缀；模板和示例同步使用新类型。
- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md、dwy-ios-development/references/pitfalls.md 和 dwy-swift-development/references/conventions.md。

### 兼容性

- 源码：破坏性改名，调用方需更新导入模块内的类型名。
- 数据：不涉及持久化格式迁移。
- 系统：沿用上一版平台要求。
- 升级：需要新命名时更新锁定版本和应用代码。

## 0.27.0 - 2026-12-05

- iOS 原生工具栏关闭项统一使用 `EToolbarIconItem.close`，默认沿用宿主主题强调色；`ESheet` 内置接入。
- `EMenuItem` 按语义显示常规、警告和危险操作，危险角色使用主题红色图标及系统危险项样式。
- `ESwipeAction` 让滑动删除使用主题危险色，危险角色优先于可选的状态色。
- 增加 iOS `EBlockingProgressOverlay`，统一居中展示转圈或进度条及可选的取消按钮。`ETaskProgress` 的行内布局仍为默认。
- iOS Playground 可预览阻断进度、菜单项和滑动操作，并补齐现有视频播放器示例。新应用模板精确依赖 0.27.0。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `foundations/apple/Docs/UI_FOUNDATION_IMPLEMENTATION.md`。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.26.0 能否不改 App 继续编 | 可以，原有调用形式和默认行内布局继续可用。 |
| 不升会怎样 | 工具栏关闭项、带状态的菜单项和阻断式等待仍需由调用方组合。 |
| 破坏面 | 无装配迁移要求。`ESheet` 的关闭项沿用统一的原生工具栏默认外观。 |
| 持久化键变化 | 无。 |

## 0.26.0 - 2026-12-05

- macOS 帮助中心的网页文档改由系统浏览器打开，并移除内置 WebKit 阅读视图及相关资源。FAQ 仍可直接在帮助中心展开。
- 新应用模板精确依赖 0.26.0。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 的帮助链接行为，并同步 `foundations/apple/Docs/Mac-Business-Kit.md`。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.25.0 能否不改 App 继续编 | 可以，`EMacHelpTopic` 和 `EMacHelpCenter` 的公开签名保留。 |
| 不升会怎样 | 帮助中心文档仍在应用内阅读，`EMacUI` 仍包含 WebKit 阅读器。 |
| 破坏面 | 点击帮助文档时交由系统浏览器。 |
| 持久化键变化 | 无。 |

---

## 0.25.0 - 2026-12-05

- macOS 新增 `EAppKitMenu`，统一构造带系统图标、快捷键和 AppKit 动作目标的原生菜单。支持复制既有系统菜单并追加操作。
- 新应用模板精确依赖 0.25.0。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，明确原生菜单入口和动作目标的生命周期。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.24.0 能否不改 App 继续编 | 可以。既有 SwiftUI 菜单接口继续可用。 |
| 不升会怎样 | AppKit 菜单构造入口尚不可用。 |
| 破坏面 | 无公开入口移除，最低系统要求不变。 |
| 持久化键变化 | 无。 |

---

## 0.24.0 - 2026-12-04

- 双端新增共享进度指示器、原生分组表单、折叠区和链接。任务进度复用共享指示器，现有键值组件提供原生表单行呈现。
- 双端补充弹出层、右键菜单、文件导入导出及系统布局入口。iOS 补充全屏呈现、原生文件分享和系统视频播放器。
- macOS 文件对话框覆盖可取消的目录选择、同时选择文件或目录以及保存位置。共享文件操作和应用可通过同一组件呈现系统分享面板。原生字段编辑器由标准输入和复合输入共用。
- 新应用模板精确依赖 0.24.0。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，明确通用组件缺口应补入 AppleAppKit，组合优先使用已有 `E` 组件。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.23.1 能否不改 App 继续编 | 可以。现有文件选择、字段和键值入口保留。 |
| 不升会怎样 | 仍使用旧版的组件范围，新封装和新系统呈现入口不可用。 |
| 破坏面 | 无公开入口移除。部署目标不变。 |
| 持久化键变化 | 无。 |

---

## 0.23.1 - 2026-12-04

- Apple 工程模板测试读取生成器的当前版本。追加平台仍用 0.21.0 验证保留旧版本和旧组件名。新项目模板精确依赖 0.23.1。
- Skill 同步检查：无需更新。本次仅修复模板测试的版本来源，公开 UI API 和接入规则与 0.23.0 一致。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.23.0 能否不改 App 继续编 | 可以。 |
| 不升会怎样 | 继续使用原有组件 API，新项目模板保留 0.23.0 依赖。 |
| 破坏面 | 无。 |
| 持久化键变化 | 无。 |

---

## 0.23.0 - 2026-12-04

- 双端通过 `E` 入口使用系统文本、图片、布局、列表、导航和工具栏。原生 sheet、提示框和确认菜单保留系统呈现与调用方的状态绑定。
- 双端 `ETextField` 新增 `axis: .vertical`，复用标准字段外观和原生多行输入。macOS `EFileDialog.chooseFiles` 支持多选及文件类型过滤，取消返回空数组。
- macOS `EPicker` 支持系统内联和单选按钮呈现。
- 新项目模板精确依赖 0.23.0。

### 兼容性

- macOS 的 EButton 和 EShareButton 使用 primary 或 secondary，普通操作省略 emphasis。iOS 保留 plain。
- 未变更持久化键、交易存储或试用数据。
- 最低 macOS 26.0（Apple Silicon）、iOS 和 iPadOS 26.0，权限不变。
- 接入方需移除 macOS 的 plain 参数，检查原先无底色按钮的布局。星标示例使用独立的原生 Toggle。

Skill 同步检查：更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和双平台 `references/design-system.md`。页面直接使用可用的 `E` 组件，缺少组合时先复用现有 `E`，确有行为缺口时在组件内部封装原生能力。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.22.0 能否不改 App 继续编 | 旧控件调用继续可用。穷举 `EPickerPresentation` 的调用方需处理新增值。 |
| 不升会怎样 | 新系统视图入口、原生呈现修饰器、多行字段和 Mac 文件多选不可用。 |
| 破坏面 | `EPickerPresentation` 新增两种呈现。无公开入口移除，最低系统要求不变。 |
| 持久化键变化 | 无。 |

---

## 0.22.0 - 2026-12-04

- 统一 `EMacUI` 和 `EIOSUI` 的公开类型与视图修饰器命名，例如 `EBusinessStandardSettings`、`EThemeManager`、`EPermissionExplanation` 和 `.eBusinessSettingsSheet`。样例和迁移说明同步到新名称。
- macOS 的 `EMenu` 支持原生主操作与下拉的分段交互。同一尺寸档的内容区图标菜单默认等宽、使用中性色。双端图文按钮在原图标位置显示进度，刷新时保持布局宽度。
- 双端新增 `ESheet` 内容壳。macOS 的 `.eSheet` 复用原生窗口模态，继承语言和主题，标准设置复用同一呈现和标题栏。Playground 可查看常用表单、帮助与反馈及关于设置页。
- macOS 补充系统窗口工具栏背景的显示入口。新项目模板精确依赖 0.22.0，已有项目增补平台时保留原依赖并使用相应命名。
- Skill 同步检查：对照 0.21.0 更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 以及 iOS、macOS 的 `references/design-system.md`，同步命名、Sheet 接入及原生控件规则。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.21.0 能否不改 App 继续编 | 使用旧公开名称的 App 升级后需要按迁移说明改名。现有 0.21.0 pin 仍可继续使用。 |
| 不升会怎样 | 继续使用旧命名、菜单样式和按钮忙碌布局，新 Sheet 和分段菜单封装不可用。 |
| 破坏面 | 两端部分公开 UI 类型和视图修饰器改名。macOS 内容区图标菜单的默认颜色及尺寸变化，图文按钮忙碌态占用原图标位置。最低系统要求不变。 |
| 持久化键变化 | 无。 |

---

## 0.21.0 - 2026-12-04

- iOS 和 macOS 新增系统工具栏组件 `EToolbarIconItem`，由宿主提供材质，支持本地化操作名称、提示和禁用状态。
- iOS 26 的浮动操作组共享原生玻璃容器，次要玻璃按钮使用中性色，主要操作继承品牌色。iOS 的根主题也向原生控件传递随外观和对比度变化的强调色。新项目模板精确依赖 0.21.0。
- Skill 同步检查：已对照 0.20.1 更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`，并同步 `foundations/apple/Docs/IOS_DESIGN_SYSTEM.md` 和 `foundations/apple/Docs/MACOS_DESIGN_SYSTEM.md` 的玻璃接入规范。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.20.1 能否不改 App 继续编 | 可以，新增组件，原 API 和最低系统要求兼容。 |
| 不升会怎样 | 继续使用旧的工具栏组合及浮动按钮主题行为。 |
| 破坏面 | iOS 根主题影响原生控件的 tint，次要浮动按钮及浮动组的外观有所调整。 |
| 持久化键变化 | 无。 |

---

## 0.20.1 - 2026-12-04

macOS 工具栏与弹窗标题区的纯图标按钮默认使用 26 × 26 pt 圆底和 13 × 13 pt 符号框。标准关闭按钮与同排新增、帮助操作共用主题，页面直接使用组件即可。新项目模板固定使用 0.20.1。

Skill 同步检查：对照 0.20.0，已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 与 `foundations/apple/Docs/MACOS_DESIGN_SYSTEM.md`。本次尺寸调整仅涉及 macOS。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.20.0 能否不改 App 继续编 | 可以，原有公开 API 兼容。 |
| 不升会怎样 | 默认圆底仍为 34 pt，符号框为 16 pt。 |
| 破坏面 | 采用默认主题的 Mac 标题区布局会缩小。显式覆盖主题尺寸的应用继续使用自定义值。 |
| 持久化键变化 | 无。 |

---

## 0.20.0 - 2026-12-03

- iOS 与 macOS 的纯图标、图文按钮统一使用 SF Symbols 图标区域，按原比例居中缩放。iOS 默认图标为 20 pt，随动态字号变化，触控区域至少 44 pt。
- Mac 内容区和标题栏分别使用主题的按钮尺寸和图标尺寸，关闭按钮与标题栏图标操作共用尺寸，保留 Esc 快捷键。
- 新项目模板固定使用 0.20.0。Skill 同步检查已对照 0.19.0，更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 的双端组件接入说明。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.19.0 能否不改 App 继续编 | 可以，现有按钮调用和系统要求保持兼容。 |
| 不升会怎样 | 继续使用旧版图标尺寸和关闭按钮外观。 |
| 破坏面 | 自定义关闭按钮尺寸的 Mac 应用应从已弃用的 `sheetCloseControlSize` 迁移到 `chromeIconSide` 和 `toolbarGlyph`。依赖原有几何尺寸的布局和截图应复核。 |
| 持久化键变化 | 无。 |

---

## 0.19.0 - 2026-12-03

- 产品合并：30 多个产品收拢为 `ESharedCore`、`EMacCore`、`EIOSCore`、`EMacUI`、`EIOSUI`，以及可选的 `ESync`、`ESocialSignInGoogle`、按需的 `EIOSPermission<Name>` 和两个 Playground。App 只需链接本端 UI 产品，一行 `import EMacUI` / `import EIOSUI` 就能拿到本端 Core 与 `ESharedCore`。
- 两端交互不同的能力按平台分开维护，不在同一接口内部用 `#if` 判断。`EPasteboard` 拆到 `EMacCore` / `EIOSCore`，`EFileDialog` 移到 `EMacCore`。
- 两端共用的纯逻辑移入 `ESharedCore`：
  - Apple 登录 `AppleSignInProvider` 原先只有 iOS 可用，现在两端都能用。
  - 购买状态机 `EPurchaseFlow`（Mac 付费弹框所用）与 `EPurchaseStore` 放在这里，界面仍由各端自己实现。
  - 同步状态 `SyncState` / `SyncPhase`，以及登录流程模型。
- Google 登录两端合并为 `ESocialSignInGoogle` 的 `EGoogleSignInProvider`。展示锚点类型 `EGooglePresentationAnchor` 在 iOS 上是 `UIViewController`，在 macOS 上是 `NSWindow`。iOS 登录页的 Google 按钮改用系统按钮和本地化文案，不再依赖 GoogleSignInSwift。
- `BusinessSyncView` 改为接收状态流 `init(states:onSynchronize:)`，`EMacUI` 不再连带 GRDB。只有用到同步的应用才链接 `ESync`。
- 新项目模板固定使用 0.19.0：
  - App 只链接 `EMacUI` / `EIOSUI`，BizFoundation 只依赖 `ESharedCore`。
  - 架构检查改为按新模块判断跨端和 UI 依赖。
- Skill 同步检查已对照 0.18.0。以下文件改用新产品结构，并补了旧名对照表：
  - `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`
  - `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md` 及 `references/design-system.md`
  - `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/SKILL.md` 及 `references/design-system.md`
  - `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-architecture/references/layering.md`
  - `tools/dwy-cli/templates/ai-tools/skills/Python/dwy-python-appkit/references/auth/v0/0.2.0.md`（原生 Apple 登录的接入产品）

### 迁移对照

| 0.18.x 产品 | 0.19.0 |
|----|----|
| CoreKit、L10nKit、LogKit、CacheKit、PurchaseCore、AuthCore、PermissionCore、AuthAppleIOS | `ESharedCore` |
| DesignCore | 内部 target，经 `EMacUI` / `EIOSUI` 再导出 |
| PermissionMac | `EMacCore` |
| PermissionIOS | `EIOSCore` |
| Permission\<Name\>IOS | `EIOSPermission<Name>` |
| DesignKitMac、BusinessKitMac、PermissionUI（Mac） | `EMacUI` |
| DesignKitIOS、AuthUI、PermissionUI（iOS） | `EIOSUI` |
| SyncCore | `ESync` |
| AuthGoogleIOS、AuthGoogleMac | `ESocialSignInGoogle` |
| DesignKitMacPlayground、DesignKitIOSPlayground | `EMacPlayground`、`EIOSPlayground` |

| 0.18.x 类型 / 入口 | 0.19.0 |
|----|----|
| `MacPaywallStore`、`MacPaywallSnapshot` | `EPurchaseStore`、`EPurchaseSnapshot` |
| `GoogleSignInProvider`（iOS）、`MacGoogleSignInProvider` | `EGoogleSignInProvider(configuration:presentationAnchor:)` |
| `BusinessSyncView(coordinator:)` | `BusinessSyncView(states: { await coordinator.states() }, onSynchronize:)` |

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.18.0 能否不改 App 继续编 | 不能。产品名全部变化，App 须按上表改 Package / project.yml 的产品和 `import`，并改上述类型名。 |
| 不升会怎样 | 0.18.0 继续可用。无法使用单行 import、macOS Apple 登录、两端统一的 Google 登录。 |
| 破坏面 | 旧产品与旧类型名直接移除，不保留兼容别名。第三方源码内部 target（PermissionFlow、PermissionsKit、SystemSettingsKit）保留上游名。最低系统仍为 macOS 26、iOS 18。 |
| 持久化键变化 | 无。Keychain、UserDefaults 和缓存目录的键不变（文件为纯移动）。日志 metadata 的 `source` 由 `LogKit` 改为 `ESharedCore`，按该值过滤日志的工具需同步修改。 |

---

## 0.18.0 - 2026-12-03

- iOS 与 macOS 的 `EButton`、`EIconAction` 可直接传 `async` 动作：按钮代管忙碌态，原位转圈、忽略连点，动作返回后恢复，离开界面时发出取消。原 `isBusy` 保留给多入口共享状态的页面。`BusinessSyncView` 与邮件登录弹层已改用该入口，删去手写的忙碌状态。
- 两端新增系统能力入口：`EPasteboard.copy`、带确认与读屏播报的 `ECopyAction`，以及基于系统 `ShareLink` 的 `EShareButton`。分享内容可用 `ESharedFile` 在用户选择目标后再生成。
- `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 新增“组件只加行为，外观交给系统”的封装原则，以及异步按钮、剪贴板和分享的规格。两端 Playground 的按钮示例增加可点击的异步刷新。
- 新项目模板固定使用 0.18.0。
- Skill 同步检查已对照 0.17.0，更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 的禁止写法清单。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.17.0 能否不改 App 继续编 | 可以。同步动作与 `isBusy` 调用不变，新增重载不产生歧义（已有测试覆盖）。 |
| 不升会怎样 | 旧写法继续可用，无法使用异步按钮、复制和分享入口。 |
| 破坏面 | 无公开 API 删除。产品自定义的同名 `EPasteboard`、`ECopyAction`、`EShareButton`、`ESharedFile` 会与基础库类型重名。最低系统仍为 macOS 26、iOS 18。 |
| 持久化键变化 | 无。 |

---

## 0.17.0 - 2026-12-03

- macOS 新增标准设置弹框，统一侧栏、分组行、图标、标题与关闭交互，使用应用注入的主题和字号。标准分类包含通用、快捷键、解锁、帮助与反馈、关于；Debug 额外提供一键解锁及宿主扩展项。
- 快捷键可通过应用已有的物理键码绑定录入，也可继续使用内置字符存储。原生录制器采用 KeyboardShortcuts 3.1.0。
- 付费弹框可配置月度、年度和买断，显示宿主购买服务的实际价格、权益与可购买状态。新 Mac 项目模板使用共享设置和付费弹框。
- Skill 同步检查已对照 0.16.0，更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 与 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`；使用示例见 `foundations/apple/Docs/Mac-Business-Kit.md`。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.16.0 能否不改 App 继续编 | 保留原设置面板、快捷键存储和付费入口。构建工具链须能解析 Swift tools 6.2 的 KeyboardShortcuts。 |
| 不升会怎样 | 原有界面继续使用，标准弹框与原生快捷键录入需升级。 |
| 破坏面 | 已使用共享设置和付费组件的 Mac 应用会采用新的视觉布局；调试解锁仅在 Debug 提供。最低系统仍为 macOS 26、iOS 18。 |
| 持久化键变化 | 无。宿主可以继续管理已有键码、账号设置和购买权益。 |

---

## 0.16.0 - 2026-12-02

- iOS 和 macOS 新增系统图标 `EIcon`，图标动作、图文按钮和图标菜单可直接传入本地化标题与 `systemImage`。应用通过根主题配置图标、间距和普通操作尺寸。按钮底板、菜单指示和交互反馈由系统绘制。
- macOS 弹窗关闭按钮及显示当前选项的菜单改用原生样式。普通图标动作的 `iconSide` 保留最小布局占位，整组外观尺寸使用 `actionControlSize`。玻璃样式按控件所在场景使用。
- `DesignKitMac` 新增 `EText` 和文字语义角色；`BusinessKitMac` 新增设置分组、信息、开关、菜单及导航行。
- 新增可选的 `DesignKitIOSPlayground`。双端组件目录提供独立图标和组合示例，Mac 目录增加双语能力说明、主题令牌预览及启动参数。SwiftPM 模块名保留，源码目录已整理。新项目模板固定使用 0.16.0。
- Skill 同步检查已对照 0.15.0，更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift-development/references/conventions.md`。macOS 平台组件复用约定见 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.15.0 能否不改 App 继续编 | 沿用原产品和常用控件入口的应用可继续编译。对公开 Playground 目录枚举做穷举匹配的代码需处理新增图标项。 |
| 不升会怎样 | 旧版继续可用，无法使用新增图标入口、主题配置和示例。 |
| 破坏面 | 系统版本会影响按钮、菜单与关闭入口的实际外观。依赖固定底板像素的快照或自行引用旧源码目录的脚本需要调整。 |
| 持久化键变化 | 无。 |

---

## 0.15.0 - 2026-11-28

- 移除 `DesignKitMac.EToolPanel`。平台示例改为展示独立工具窗，生成的新项目固定使用本版。
- 补充 0.14.1 关闭按钮的可运行示例与中英文说明，使公开组件目录完整覆盖现有控件。
- Skill 同步检查更新了 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md`，按确认、工具窗口和面板三种用途说明迁移方式。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.14.1 能否不改 App 继续编 | 使用 `EToolPanel` 的 macOS 应用需要迁移。其余公开 API 可继续使用。 |
| 不升会怎样 | 仍可使用原有工具面板。 |
| 升上来可选/必改项 | 确认操作使用 `EAlert`，可缩放的工具窗使用 `EToolWindow`，需要面板行为的工具使用 AppKit `NSPanel` 并由宿主管理生命周期。 |
| 最低系统与存储 | iOS / iPadOS 18.0、macOS 26.0、Swift 6.0，持久化格式不变。 |

## 0.14.1 - 2026-11-28

- macOS 弹窗关闭按钮统一为 24 pt 可见圆盘、34 pt 点击区域。设置弹窗将分类标题与关闭按钮排在同一行，滚动正文时仍可关闭。
- 兼容已有调用；自定义弹窗可直接使用 DesignKitMac 的 `ESheetCloseButton`。Skill 已同步更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`。

## 0.14.0 - 2026-11-23

- macOS 错误弹框改用 `EErrorAlert`，由应用层持有错误消息并挂载。移除小写 `eErrorAlert`。短暂反馈用 `EToast`，页内持续反馈用 macOS `ENotice` 或 iOS `EInlineNotice`。
- 新增 `EMainWindow`，让 Window 菜单和 Dock 共用主窗恢复，优先调前现有窗口或恢复最小化窗口。
- `BusinessKitMac` 新增 `MacGlobalHotkey`，应用可持有系统热键注册，松键时接收动作，停用或改绑时释放注册。
- Skill 同步检查更新了 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-ios-development/references/design-system.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md`，同步反馈选型、错误弹框迁移、主窗和热键接入。Swift 通用规则和最低工具链保持原样。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.13.2 能否不改 App 继续编 | 仍调用 `.eErrorAlert(...)` 的 macOS 项目需迁移。iOS 既有反馈 API 继续兼容。 |
| 不升会怎样 | 继续使用既有弹框和窗口入口，无法获得主窗恢复和系统热键。 |
| 升上来可选/必改项 | 小写错误弹框改为 `.modifier(EErrorAlert(...))`。主窗恢复和系统热键按需接入。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0。 |

## 0.13.2 - 2026-11-23

- 修复 macOS 26 菜单按钮忽略已选标签宽度上限的问题。菜单仍使用系统单选行为，按钮通过 SwiftUI 布局标签和箭头。
- Skill 同步检查：无需更新。与 0.13.1 相比，公开 API、调用方式、示例路径、权限和最低工具链均一致，本次实现落实已有的按钮宽度契约。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.13.1 能否不改 App 继续编 | 可以。已有 `selectedLabel` 调用自动修复。 |
| 不升会怎样 | macOS 26 上，已选长标签可能超过 `maxLabelWidth`，0.13.1 的发布工作流未通过该回归检查。 |
| 升上来可选/必改项 | 没有必改项。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0。 |

## 0.13.1 - 2026-11-23

- 修复 `BusinessGeneralSettings` 的通用设置布局。语言、外观和字号共用一张卡片，分隔线留在卡片内。
- macOS 菜单式 `EPicker` 增加可选的 `selectedLabel` 和 `maxLabelWidth`。通用设置的菜单按钮按当前值布局，候选项的长度独立计算，语言按钮的标签宽度有上限。
- Skill 同步检查更新了 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`，记录菜单式选择器的新入口和使用边界。iOS、权限、生命周期及最低工具链契约保持原样。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.13.0 能否不改 App 继续编 | 可以。使用 `BusinessGeneralSettings` 的应用随依赖升级获得修复。 |
| 不升会怎样 | 通用设置分隔线仍可能各自成卡片，菜单按钮可能被未选中的长选项撑宽。 |
| 升上来可选/必改项 | 没有必改项。自有设置页的菜单式 `EPicker` 可按需传入 `selectedLabel`。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0。 |

## 0.13.0 - 2026-11-22

- 新增可选 macOS 产品 `BusinessKitMac`，提供共享设置面板、默认偏好与自定义设置页、购买模态、帮助反馈、原生保存分享与日志导出、快捷键设置、评分、账号及同步状态。使用 `swift run MacBusinessGallery` 可用示例配置体验接入流程。
- `PurchaseCore` 新增可处理终身买断和自动续订的 `StoreKitPurchaseStore`，支持商品、恢复、待批准及已验证的有效权益。原 `LifetimeStore` 入口继续可用。
- Skill 同步检查更新了 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`，补充可选产品、购买与接入说明。iOS 与 Swift 通用规则保持现有使用方式，iOS 仍可直接消费共用购买核心。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.12.0 能否不改 App 继续编 | 可以。新 macOS 产品按需选用，现有购买调用保留公开接口。 |
| 不升会怎样 | 继续使用原设置和购买实现。共享业务页面与多商品购买核心从 0.13.0 起可用。 |
| 升上来可选/必改项 | 新接入时核对应用偏好、窗口宿主、权限和商品。需要替换支付实现的应用先做 StoreKit 沙盒验收。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0，均未提高。 |

## 0.12.0 - 2026-11-22

- `DesignKitMac` 默认采用 ADBox macOS 的冷静蓝、分层灰阶与语义状态色。系统明暗和增加对比度外观使用同一套主题角色。标准正文为 13 pt，次要文字为 11 pt。
- 新增 `ETypography(bodySize:)`，统一应用自定义字体和 AppKit 编辑器字号。设置页、Toast 和新建 macOS 工程首页读取共享主题，应用可按窗口或子树覆盖。这次变更仅涉及 macOS 主题与共享版本锁定。
- Skill 同步检查已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/design-system.md`，记录默认主题、字号入口和应用覆盖方式。iOS 与 Swift 通用开发规则无需更新，iOS UI、依赖初始化和工具链要求未变。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.11.0 能否不改 App 继续编 | 可以。公开 API 保留，使用标准主题的 macOS 页面会采用新的默认配色和字号。 |
| 不升会怎样 | 继续使用原主题与字号，无法通过 `ETypography(bodySize:)` 派生应用的字号档。 |
| 升上来可选/必改项 | 无必改调用。重新验收浅色、深色和增加对比度外观。自设品牌可继续使用现有主题环境覆盖。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0，均未提高。 |

## 0.11.0 - 2026-11-19

- 移除 DesignKitMac `eWindowOverlay`。页内叠加弹框需要自行拦截鼠标、键盘、快捷键、菜单与焦点，范围难以完整覆盖；模态弹框统一改用 SwiftUI `.sheet` / `.alert` / `.confirmationDialog` 或 AppKit sheet。
- Playground 平台对话框演示改为原生 `.sheet`，示例启动参数改为 `--platform-host-preview`；删除对应 9 项页内弹框测试。`ePreventsSidebarCollapse` 保留。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift-development/references/presentations.md`，要求模态弹框使用系统模态并禁止页内叠加模拟模态，记录迁移方式。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.10.1 能否不改 App 继续编 | 不能。调用 `eWindowOverlay` 的 App 编译失败，其余公开 API 不变。 |
| 不升会怎样 | 0.10.x 继续可用，但页内弹框的输入隔离边界仍需宿主自行补齐。 |
| 升上来可选/必改项 | 必改：把 `eWindowOverlay` 面板内容迁入 `.sheet`，删除为其补的菜单阻断和事件监听，重新验收键盘与焦点。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0，均未提高。 |

## 0.10.1 - 2026-11-18

- 修复 DesignKitMac `eWindowOverlay` 的模态输入隔离：禁用底页 SwiftUI 控件及快捷键，拦截所属窗口内面板之外的鼠标和手势输入，保留透明背景，不绘制灰色蒙层。
- 弹框自动获得焦点，Tab / Shift-Tab 不进入底页；关闭后恢复焦点，多层弹框仅最上层响应，窗口关闭时清理监听。面板快捷键和文本编辑保留 AppKit 原生分发。
- 补充 SwiftUI 挂载、透明像素、焦点、普通输入、多行 Return、快捷键、层级与监听清理测试；新增透明模态演示入口，同步生成器与 Playground 版本。
- 明确宿主须使用同一呈现状态禁用应用级业务菜单及自行安装的事件监听，不能将页内承载当作全应用模态会话。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift-development/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-swift-development/references/presentations.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md`，覆盖输入隔离、透明背景、焦点及宿主边界；iOS 复用共通规则，无独立 API 或最低系统变化。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.10.0 能否不改 App 继续编 | 可以。公开调用签名保持不变，修复既有模态行为；底页控件显示正常禁用样式。 |
| 不升会怎样 | 0.10.0 继续可用，但页内弹框不提供本版完整的焦点及底页快捷键隔离。 |
| 升上来可选/必改项 | 需要修复时精确锁定 0.10.1；检查宿主已有焦点拦截逻辑，避免重复处理，并按文档阻断应用级业务菜单与自定义监听。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0，均未提高。 |

## 0.10.0 - 2026-11-18

- DesignKitMac 新增 `eWindowOverlay`，在窗口内容区居中呈现无蒙层的自定义弹框，随内容区缩小并拦截底页点击。宿主提供内容、呈现状态及焦点策略。
- DesignKitMac 新增 `ePreventsSidebarCollapse`，用于 SwiftUI 原生分栏的侧栏内容。
- 同步生成器、接入示例和 DesignKitMac Playground 的版本。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/SKILL.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos-development/references/presentations.md`，覆盖无蒙层、组件复用及宿主交互职责。iOS 和通用 Swift 的接入约束未受影响。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.9.0 能否不改 App 继续编 | 可以。新增两个 macOS 视图修饰器，现有 API 保留。 |
| 不升会怎样 | 0.9.0 继续可用，缺少页内弹框与侧栏防折叠修饰器。 |
| 升上来可选/必改项 | 需要时锁定 0.10.0 并按 macOS 文档接入新修饰器。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0。 |

## 0.9.0 - 2026-11-17

- 新增 20 个按需权限产品：共享状态与请求合并、iOS 分权限申请、macOS 系统设置引导和可选 PermissionUI；保留 limited、restricted、provisional、unknown 等真实状态，不把设置跳转成功当作授权成功。
- 纳管 PermissionsKit 12.0.0 与 PermissionFlow 2.11.4 的固定上游源码、MIT 声明与补丁记录；权限产品按需链接，不自动向宿主添加用途声明或权益。
- DesignKitIOS 新增 EAlert、EConfirm、EErrorAlert 三个公开 ViewModifier，以 .modifier(...) 使用；保留原生确认、取消与危险角色，错误消息关闭清空，不隐式重试。
- Apple 工作区从 ios/ 迁至 foundations/apple/，仓库根 Package.swift 和原有 SwiftPM 产品名保持；模板统一 App、Features/BusinessUI、BizFoundation、AppleAppKit 四层，支持 ios、macos、apple 形态和保留既有端配置的 --add-platform。
- 生成器、Playground 和当前接入示例同步精确版本 0.9.0；恢复历史 0.8.1/0.8.2 发布记录。CI 增加 macOS 26 / 27 ARM64 双环境及权限目标编译，模板回归使用真实 XcodeGen 和 SwiftPM 工具。
- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/SKILL.md，及 dwy-apple-architecture、dwy-ios-development、dwy-macos-development、dwy-swift-development 对应规则和引用资料，覆盖目录迁移、四层模板、权限产品与新弹框的调用和生命周期约束。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.2 能否不改 App 继续编 | 原有 SwiftPM 产品及 API 保留；引用仓内旧 ios/ 路径的脚本需改为 foundations/apple/。新生成工程的目录结构改变，既有应用不自动迁移。 |
| 不升会怎样 | 0.8.2 继续可用，但缺少权限产品、iOS 三类系统弹框和新版四层脚手架。 |
| 升上来可选/必改项 | 精确锁定 0.9.0 并更新 revision；权限按需链接，宿主配置用途声明、entitlements、签名与业务恢复；导入新增弹框时使用公开大写 E 类型。已有应用不自动升级。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0；权限第三方源码随仓库纳管，既有产品不隐式依赖全部权限框架。 |

## 0.8.2 - 2026-11-17

- 包含 0.8.1 的 macOS 共享 UI 回收；修复应用图标回归中依赖 TIFF 二进制逐字一致的错误假设，改为验证真实应用图标、显式应用路径与缺失应用符号语义。
- 0.8.1 标签保留，发布 CI 因上述测试在 macOS 26 上失败，未创建正式 Release；本版使用新标签重新完整验证，不覆盖历史标签。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0 / 0.8.1 能否不改 App 继续编 | 可以，0.8.2 仅修正测试及发布版本，运行时 API 与 0.8.1 一致。 |
| 不升会怎样 | 0.8.0 缺少新增共享 UI 入口；0.8.1 不包含本次 CI 测试修复。 |
| 升上来可选/必改项 | 消费新组件的项目精确锁定 0.8.2 并更新 revision，保留原有取消与授权流程。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0、Swift 6.0；第三方运行时依赖未变。 |

## 0.8.1 - 2026-11-17

- macOS 新增共享页头、设置页、操作行、侧栏项、管理列表、可排序列表、应用图标和进度面板组合，统一使用 DesignKitMac 的主题与语义令牌。
- 新增 EAlert、EFileDialog、EToolPanel、EToolWindow 和 ESettingsWindowChrome，集中管理平台展示与系统适配；文件授权、危险操作和任务生命周期继续由调用方负责。
- EContentState 增加可选图标，ELabelValue 支持 Text 标题；补齐八个 Playground 目录入口、中英说明、可复制示例及平台宿主演示。
- 保留旧 API；本次正式版不纳入其他工作区中的目录迁移或权限模块开发。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0 能否不改 App 继续编 | 可以，新增 API 和可选参数保持现有构造入口兼容。 |
| 不升会怎样 | 既有功能继续可用，但无法消费新的页面组合与平台展示入口。 |
| 升上来可选/必改项 | 需要新组件的项目精确锁定 0.8.1 并更新 revision；迁移系统弹框时保留取消、错误和 security scope 的业务处理。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0、Swift 6.0；第三方运行时依赖未变。 |

## 0.8.0 - 2026-11-16

- AppleAppKit 全部 iOS / macOS 基础模块统一转为正式版 0.8.0；Playground 目录、双语说明和复制资源同步正式版本，历史 Beta 标签与验证记录保留。
- 两端新项目生成器统一精确锁定 0.8.0，替换 iOS 的 0.8.0-beta.4 与 macOS 的 0.4.1；同步模板回归和 Mac 架构文档入口。
- 纳入 beta.6 后已有的共享动效与 iOS 模板组件接入；本次转正不改变公开 API、第三方依赖或最低系统要求，不将历史测试扩大解释为全平台交互验收。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0-beta.6 能否不改 App 继续编 | 可以，转正只统一版本及模板引用；共享动效为增量 API。 |
| 不升会怎样 | 原 Beta 版本继续可用，但不会获得正式版本标识及后续共享动效。 |
| 升上来可选/必改项 | 显式锁定 0.8.0 并核对 revision；从 0.4.1 升级的 Mac 项目须同时阅读 0.5–0.8 的历史兼容说明并验收宿主。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0；第三方运行时依赖未变。 |

## 0.8.0-beta.6 - 2026-11-14

- iOS 新增共享 EToast 紧凑轻提示：主题背景、细边框、圆角和状态图标，无可见关闭按钮。ENoticeHost 根据消息类型选择短暂或持续展示；原文短反馈支持 tone、自定义图标和重复触发计时，读屏与宿主生命周期沿用 ENoticeCenter。
- iOS EInlineNotice 与 Mac ENotice 默认将状态、操作同行排列，长文案、空间不足和 iOS 辅助字号允许增高，避免复制等轻反馈变成带操作的大卡片。Mac EToast 支持指定停留时长，默认两秒保持不变，ADBox 可沿用 1.2 秒。
- 保留 ENoticeHost 非泛型公开类型及原构造入口；示例、双语说明、Playground 版本和回归同步更新。拟发布的干净源码通过全量 228 项 SwiftPM 测试，其中 Mac 组件 20 项；本机 iOS 18.6 / 26.5 各完成 14 项单元及 1 项原生明暗 UI 回归。实际 App 接入与正式发布 CI 另行记录，不把组件测试等同于全产品验收。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0-beta.5 能否不改 App 继续编 | 可以，保留现有构造入口和公开类型；新增短反馈与时长参数为可选能力。持续通知默认外观改为紧凑布局。 |
| 不升会怎样 | beta.5 继续可用，但 iOS 缺少独立轻提示视图，两端持续通知仍使用较大的卡片布局。 |
| 升上来可选/必改项 | 显式锁定 0.8.0-beta.6 并核对 revision；ADBox iOS 将原页内计时迁入共享中心，Mac 可显式传 1.2 秒。需阅读或处理的信息继续使用持久通知。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0；第三方运行时依赖未变。 |

## 0.8.0-beta.5 - 2026-11-12

- Mac EMenu 在原生 Menu 上默认使用 `titleAndIcon`，保留调用方 Label 图标；纯 Text 不制造图标，触发器 label 闭包内仍可用 `iconOnly` 覆盖。EPicker 只调整 menu 分支，segmented、tag、Binding、禁用与原生动作语义保留，公开构造签名不变。
- 更新菜单与选择器真实 fixture、复制源码、双语说明及目录版本；新增统一平台兼容记录，区分最低支持、SDK 编译、自动化与实际交互。
- 本机 macOS 27.2.1 arm64、Xcode 27.2（27B52）/ macOS SDK 27.2，最终 Mac 19 项与 Playground 7 项定向测试通过，Gallery 构建与签名验证通过，22 份 fixture / 44 份双语说明同源检查通过。候选实现曾核对普通 SF 图标、纯 Text 菜单 AX 与动作计数；最终 Menu 整体策略后的分组、子菜单和 Picker 完整 GUI 复核因 CUA 超时未完成。macOS 26 运行、完整 IME / VoiceOver 与本版 iOS 新增运行回归未验，不能将局部证据泛化为系统 27 全量适配。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0-beta.4 能否不改 App 继续编 | 可以，公开签名未变；Mac 菜单中的 Label 默认保留图文，原生 Text 选项不补图标。 |
| 不升会怎样 | beta.4 继续可用，但 macOS 27 的菜单可能按系统默认隐藏调用方提供的图标。 |
| 升上来可选/必改项 | 显式锁定 0.8.0-beta.5 并核对 revision；需要图文的选项传 Label，纯文字传 Text，纯图标触发器在 label 闭包内声明 iconOnly，并验收实际菜单。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0；适配 macOS 27 不提高最低版本，第三方运行时依赖未变。 |

## 0.8.0-beta.4 - 2026-11-12

- Mac 的 EToast 改为紧凑的图标与文字提示，不再使用持久通知的宽卡片或显示关闭按钮；保留两秒自动消失、消息替换取消、悬停与焦点暂停、VoiceOver 公告和可访问关闭动作。重要通知仍使用 ENotice。
- Playground 目录、双语说明及生成 Index 同步当前版本，并检查文档 Package 字段与目录版本一致，避免展示过期包版本。
- 本机完整 SwiftPM 测试 228 项通过，其中 Mac 组件 19 项；新增短提示尺寸与长文换行覆盖。Playground 同源检查及文档版本回归通过；前台与完整读屏交互仍须目标系统验收。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0-beta.3 能否不改 App 继续编 | 可以，公开构造入口保留；EToast 的关闭文案用于可访问关闭动作，不再生成可见按钮。 |
| 不升会怎样 | beta.3 继续可用，但轻提示仍是带关闭按钮的通知卡，Playground 的版本文案仍停留在 beta.2。 |
| 升上来可选/必改项 | 显式锁定 0.8.0-beta.4 并核对 revision；短成功提示使用 EToast，需要持续阅读或操作的信息仍使用 ENotice。 |
| 最低系统 | iOS / iPadOS 18.0、macOS 26.0 Apple Silicon arm64、Swift 6.0；第三方运行时依赖未变。 |

## 0.8.0-beta.3 - 2026-11-12

- Mac 浮动区域的非危险次要按钮取消显式品牌 tint，使用原生中性玻璃，避免帮助、关闭等自定义灰色图标落在饱和品牌色背景上。主操作与危险角色着色保留；公开 API、依赖及持久化键不变。EIconAction 复用同一规则，调用方无需逐页修改。
- 本机 macOS 27.2.1 的完整 SwiftPM 测试 227 项通过，其中 DesignKitMac 18 项、Playground 7 项。最终外观仍需在实际应用和目标系统验收，不能用宿主布局测试代替视觉结论。

### 兼容性

| 项 | 结论 |
|----|------|
| 相对 0.8.0-beta.2 能否不改 App 继续编 | 可以，公开接口未变；非危险浮动次要按钮的背景从品牌着色改为原生中性玻璃。 |
| 不升会怎样 | beta.2 继续可编译，但其浮动次要按钮仍会被显式品牌 tint 着色，自定义灰色图标可能对比不足。 |
| 升上来可选/必改项 | 显式锁定 0.8.0-beta.3 并核对 revision；确认自定义图标在明暗主题及实际材质下的对比度。主要操作和危险角色保留原着色。 |
... (+286 lines) [see remaining: rtk proxy git show HEAD:ios/CHANGELOG.md | tail -n +96]
