---
name: dwy-apple-appkit
description: 接入、开发、排查、升级或评审 AppleAppKit 时使用，涵盖 SwiftPM 版本、EIosKit 和 EMacKit 组件选型、Playground 示例及迁移。
---

# AppleAppKit 自有基础库

设计页面时先明确业务任务，再查[组件选型与视觉规则](references/ui.md)。整页模板可选。优先复用控件与容器，颜色、字体、圆角、间距、边框和状态反馈沿用所在平台的主题。布局、导航、信息顺序和操作组合由产品决定。独立窗口要传递同一套主题偏好。

**界面交付必检**

- macOS 弹窗使用 `ESheet` 或 `EBusinessSheetHeader` 的 `toolbar` 插槽。复制、分享、帮助等操作直接放入插槽，继承与关闭按钮相同的点击区域和反馈。子组件禁止覆盖 `.eControlPlacement` 或自绘悬停底色。仅系统窗口工具栏使用 `.toolbar`，页内常驻操作组使用 `.contentToolbar`。验收时对照关闭按钮检查鼠标悬停、键盘聚焦及禁用状态。
- 修改前找一个同平台同类页面或 Playground 示例，列出要复用的容器、行和操作控件。同层级的主次操作、危险态、禁用与加载反馈必须一致。
- 自绘区域使用 `@Environment(\.eControlTheme)` 的语义值。禁止复制默认数值、重复叠加卡片背景和内边距、用局部颜色或固定高度重画已有控件。确需例外时说明平台或业务原因与适用范围。
- 先确认目标平台和锁定版本，再按 dwy-macos 或 dwy-ios 核对同类控件。把布局差异留在业务层，通用样式修正回到主题或对应组件。
- 验收时核对浅色、深色、长文案和关键状态。切换布局须保留选择、筛选和编辑状态。交付说明实际检查项与未验证项。

**5.1.2 接入约定。** 先查消费项目的精确版本，4.x 项目使用对应标签的接口，禁止提前更新版本。下文组件示例采用 5.1.2 命名。迁移对照见 `foundations/apple/Docs/MIGRATION.md`。

- 分段选择统一用 `ESegmented("范围", selection: $mode) { ... }`，内容使用 `.tag` 提供与绑定类型匹配的稳定标签。单项禁用用 `.eSegmentDisabled(flag)`，整组用 `.disabled(flag)`。macOS 默认高 36 pt，iOS 为胶囊形，点击高度至少 44 pt。选中背景由组件滑动，业务不要增加外框、动画或自绘选中样式。
- 输入用 `EInput`，显式输入类型用 `EInputType`。进度用 `EProgress`，分享用 `EShareButton`，Mac 工作区标签用 `ETabs`。
- 功能图标用 `EIcon("star")`，普通图片用 `EImage`。原生 Image 参数用 `Image(lucide: "star")`。保留按钮等组件的 `systemImage` 参数。

简短只读说明用锚定触发控件的 `EPopover`，点击外部由系统收起，不加“关闭”“知道了”或 ×。普通菜单和选值用 `EDropdown`。自定义浮层内单选完成后调用 `dismiss()`，多选、滑块等连续调整保持打开。需要明确确认时 SwiftUI 用 `.eAlert`，仅 macOS AppKit 需要原生返回码时用 `EAlert`。复杂表单用 `ESheet`。iOS 紧凑布局若适配为 sheet，按实际呈现提供退出路径，不能只依赖点击外部。

## 先确定消费版本

核对每个目标的实际依赖、`Package.resolved` 和 checkout revision。以锁定版本的清单、公开声明和示例为准。维护基础库时查工作区源码。应用升级须获授权，按已发布版本精确锁定，不把主干能力当作已安装能力。

- **0.45.0** 的共享入口为 `ESharedCore`，iOS 使用 `EIOSUI` / `EIOSCore`，macOS 使用 `EMacUI` / `EMacCore`，设计模块为 `EDesignCore`。更早版本按对应标签核实，0.18.x 及更早的设计产品为 `DesignKitIOS`、`DesignKitMac`。
- **1.0.0** 改用 `ESharedKit`、`EIosKit`、`EMacKit`。同步修改依赖、导入、权限类型与测试，不留旧入口。见 `foundations/apple/Docs/MIGRATION.md`。下文的 0.x 版本号标明能力引入或变化时间，不代表当时使用 1.0.0 模块名。
- **2.0.0** 将 iOS 单项权限产品合并为 `EIOSPermission`，定位改用 `EPermissions.location`。删除 `ESocialSignInGoogle` 依赖与导入，改用本端 Kit 的 Google 登录入口。`ESharedKit` 会引入 GoogleSignIn SDK。源码根目录改为 `foundations/apple/packages/`。从 0.45.0 直升时也要应用 1.0.0 的映射。
- **2.0.1** macOS 的 `EControlPlacement` 新增 `.contentToolbar`。穷举场景的 switch 需补齐此分支。页内常驻操作组使用新场景，窗口工具栏保留 `.toolbar`。
- 历史缓存可能将 3.0.0 解析为旧的操作栏提交。接入本版组件请精确锁定 5.1.2，并核对检出提交与远端标签一致。
- **4.0.0** 移除旧下拉、设置行及 iOS 外观和语言专用入口。按统一下拉与设置项章节迁移，更新业务代码、测试和示例。
- **3.1.0** 在场景根注入 `.eControlTheme(theme)`，用 `theme.size.action` 设置内容区基准高度。自绘内容使用语义色，品牌渠道与原生材质保留系统或品牌配色。
- **3.0.2** 修正 macOS 内容区动作菜单高度，使用主题尺寸，业务不再单独设置高度和圆角。
- **3.0.1** 功能图标改为 Lucide SVG。升级时按[图标迁移与组件选型](references/ui.md)替换双端图标名，复查自定义布局和动态配置。双端启用新版默认配色，macOS 新增可编辑的 `ETabBar` 和 Playground 组件概览。
- 新项目按 `dwy-apple-architecture` 建立共享业务核心和所需平台目标，按 `dwy-ios`、`dwy-macos` 完成平台装配。追加平台时使用独立 Bundle ID，保留原端与核心包，不覆盖已有目录、不自动升级依赖。只有采用对应本地化能力的目标才用 `ELocalizationManager` 和 `AppLanguage`。

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。详见 [商品与权益](references/ui.md)。

UI 尺寸统一使用 pt，包括布局、间距、圆角和自绘描边。禁止用 px 定义尺寸或按 `displayScale`、`backingScaleFactor` 反算线宽。自绘控件边框默认 1pt，复用主题。系统分隔线和焦点环由系统绘制。位图采样与导出分辨率不属于 UI 尺寸。

涉及 UI 选型、Playground 或升级时先读[组件选型与迁移](references/ui.md)。先确认应用锁定的版本，再查该版本的示例、公开声明和接入约束。

AppleAppKit 0.44.0 起，在窗口全宽根视图用 `eWindowToolbarActions` 组合右侧操作。主操作常驻，窄窗口将辅助按钮收进更多菜单。5.0.0 起用 `EBadge(count:)` 包裹单个按钮标签，4.x 使用 `eToolbarBadge`，组内不叠加玻璃背景。导航标签独立放在导航位。

macOS 主窗口标记、恢复与 Dock 重开共用一个 `EMainWindow` 的 `marker`、`show(in:open:)` 和 `handleDockReopen(in:hasVisibleWindows:open:)`。新窗口挂载后才能执行的业务动作留在宿主。

macOS 0.40.0 起，`EPasteboard.copy(_:to:)` 返回系统写入结果，只有成功才能提示已复制。原位反馈用 `ECopyButton`，失败提示通过 `onFailure` 提供。iOS 和旧版 macOS 的复制接口无返回值。

AppleAppKit 0.28.0 将自有工具和界面统一为 E 前缀，例如 EAppLog、ESyncCoordinator 和 EIOSPlayground。升级时直接替换 Swift 类型引用。

0.35.0 之后的主干源码要求 iOS / iPadOS 26.0。升级前对齐应用、扩展、测试宿主和项目自有包的部署目标。仍需支持 iOS 18 的项目保留 0.35.0，按所选标签核对系统要求。

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

AppleAppKit 0.34.0 起，macOS 使用 `.eSheet` 呈现，`ESheet` 固定标题、可选工具栏和底部操作。表单用 `.scroll`、状态用 `.center`、预览用 `.fill`。宿主保持尺寸稳定，仅在正文切换加载与结果。见 `foundations/apple/Docs/Mac-Platform-Dialogs.md`。

macOS 弹窗显式关闭入口使用 `ESheetCloseButton`（0.14.1 起）。与标题同行，保留 Esc、扩大的点击区域和本地化辅助功能名称。按锁定版本使用组件提供的外观，页面不补画圆盘或边线。普通图标操作使用 `EButton` 并传 `iconOnly: true`。

AppleAppKit 0.31.0 起，字段旁的简短说明使用 `EHelpButton(_:message:)`，在模态框内也锚定触发按钮。

当前 macOS 源码菜单栏使用 `EMenuBarExtra`、`EStatusMenuLayout` 和 `EStatusMenuFooterItem`。普通多级命令嵌套 `EDropdown`。复杂面板的子菜单入口用 `EStatusMenuRow`，同级行共用一个 `@State` 持有的 `EStatusMenuSubmenus`，通过 `.eStatusMenuSubmenu(_:in:content:)` 绑定。需要焦点的窗口操作交给环境中的 `eStatusMenuPresentation.perform`。业务侧提供内容、状态标识和动作，避免复制菜单宿主或自行计时。

以下规则适用于 `EButton` 已支持 `iconOnly` 的版本。先查项目锁定版本，旧版本按该版本公开 API 调用。从 3.0.1 起，macOS 和 iOS 的功能图标必须统一使用 `ELucide` 收录的 Lucide SVG。传本地化标题和 `systemImage`，值为已收录的 Lucide 小写短横线名称。禁止使用 SF Symbols、emoji 或其他功能图标库。品牌 Logo、应用原图、用户内容与系统自绘标记除外。iOS 图标随动态字号缩放。
### macOS 窗口与分组列表（5.1.2 源码）

- 弹窗用 `ESheet`，标题栏操作直接放 `EButton`。弹窗标题栏和标签共享 `compactActionHeight`（标准 32 pt），独立窗口工具栏才用 `.toolbar`。分段选择使用 `ESegmented`，macOS 默认高 36 pt。选中背景由控件滑动，业务只提供绑定和带 `.tag` 的选项。
- 工作区一律使用 `ETabs`。简单页面绑定数组。宿主管理会话时传入只读数组、非可选选择绑定、`addTitle`、`status` 和增删回调，在完成确认后更新数组。不要在外部另画加号。
- 单操作列表用 `EItemGroup(.summary, maxVisibleRows: 3)` 或 `EItemGroup(.compact)`，行用 `EItemRow(systemImage:tint:action:content:)`。分组负责背景、圆角、分隔线和滚动。设置项仍用 `ESettingsGroup`。
- 普通图标用 `EIcon("star")`。原生 Image 参数用 `Image(lucide: "star")`，已有 macOS 图标或图片可取 `.native`，原生菜单着色用 `EImage.menuIcon`，Apple 登录品牌标志专用 `EImage.appleSignInLogo`。

### 统一下拉与设置项（4.0.0，3.x 不可用）

- 先检查项目精确依赖。使用本契约时，两端下拉只用 `EDropdown`。操作菜单传 `EAction`，单选传 `Binding<Value>`，多选传 `Binding<Set<Value>>`，选择模式统一传 `[EDropdownOption<Value>]`。5.1.2 源码的分段选择用 `ESegmented`。
- 设置页只用 `ESettingsGroup` 和 `ESettingsRow` 的 `picker / toggle / value / navigation / action / destructive / input / slider`。普通行禁止手绘背景、分隔线和下拉箭头。进入子页用 navigation，直接执行用 action。
- 个性化优先 `ESettingsRow.custom("标题") { ... }` 替换右侧控件。整行布局无法复用时用 `ESettingsRow.custom { ... }`，分隔线和背景仍由分组负责。选择记忆由业务绑定现有持久化设置，组件不私存值。Lucide 图标使用 `systemImage:`。

执行操作统一用 `EButton`，默认显示文字，传 `systemImage` 显示图文，再传 `iconOnly: true` 仅显示图标，弹出操作菜单用 `EDropdown`。AppleAppKit 3.0.1 起，macOS 内容区文字和图文按钮由主题统一绘制，系统工具栏和浮动操作保留原生样式。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。iOS 普通操作默认透明。3.1.0 起，macOS 内容区图文菜单、按钮、输入框和搜索框默认共用 `theme.size.action`（36 pt），菜单式选择器同步最小布局高度。工具栏、纯图标菜单和拆分菜单保留原生尺寸。下拉单选和多选均传 `EDropdownOption` 列表，触发器只展示当前选择。iOS 自定义复合标签自行布局指示器，纯图标菜单无需添加箭头。macOS 其余悬停、按下和焦点反馈由系统处理，iOS 触控区域至少 44 × 44 pt。持续选中使用 `.eActionSelected(_:)`，业务层无需指定位置、底色或按压样式。

绑定选值用 `EDropdown`，承载自定义内容用 `EPopover`，复制用 `ECopyButton`，分享用 `EShareButton`。macOS 弹窗关闭用 `ESheetCloseButton`，帮助用 `EHelpButton`，系统工具栏用 `EToolbarIconItem`。组件名不带 Mac 或 IOS 前缀，平台由模块区分。

macOS 纯图标操作由同一层设置按钮边长与符号边长。同一行使用相同 placement 和主题，Lucide 图标走 `EButton("刷新", systemImage: "refresh-cw", iconOnly: true) { }` 或在图标槽传 `EIcon`，保留原始宽高比。标题栏的帮助、新增和关闭共用 toolbar 尺寸。先核对锁定版本是否实现这套固定尺寸规则。

从 0.21.0 起，按宿主选择材质：系统工具栏里的纯图标操作使用 `EToolbarIconItem`，由系统提供材质和点击区域；浮动操作区用 `EActionGroup` 配合 `.eControlPlacement(.floating)`；表单、列表和普通卡片沿用内容主题。每个独立 scene 注入一次主题。

macOS 和 iOS 同组同层级的按钮及菜单触发器共用主题、底色或材质与前景色。图文按钮的功能图标继承文字颜色，并排图文控件对齐高度和圆角。主操作、危险角色和不同交互状态使用各自的语义样式。按 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 在浅色和深色下验收。

从 0.27.0 起，iOS 原生工具栏的关闭操作使用 `EToolbarIconItem.close`，继承 scene 的主题强调色。原生菜单用 `EAction`，滑动操作用 `ESwipeAction`。普通菜单项沿用强调色，状态异常传 `tone: .warning`，删除等危险操作传 `role: .destructive` 使用危险色。调用方提供本地化文案和动作，无需设置颜色。需要阻断页面操作时用 `.eProgress`，内置转圈或进度条，可选取消回调。行内进度继续用 `EProgress`。

## 双端组件命名与平台分工

支持三档字号的版本在各场景根使用 `.eControlTheme(.standard, textSize: .standard)`，3.0.1 起两端默认使用浅灰背景和白色卡片，普通深色使用深灰背景和较亮的卡片，保留系统蓝。旧版本按对应标签核对。小、标准、大对应 `.small`、`.standard`、`.large`。iOS 相对系统动态字体调整并保留辅助字号，macOS 相对宿主正文调整。使用 Mac 业务偏好时由 `.eBusinessPreferences` 一次注入。旧版 Mac 的 `.extraLarge` 迁移到 `.large`，接入前核对锁定版本。按钮和输入框复用本端组件，无需叠加背景或固定高度。

- 从 0.22.0 起，双端公开 UI 类型统一用大写 `E` 前缀，视图修饰器用小写 `e` 前缀。标准业务设置使用 `EBusinessStandardSettings` 和 `.eBusinessSettingsSheet`，外观管理使用 `EThemeManager`。已锁定 0.21.0 的项目继续按旧 tag 查证名称。
- 从 0.22.0 起，双端原生 Sheet 内容可使用 `ESheet`。macOS `.eSheet` 继承宿主语言和主题，由系统管理焦点与输入隔离；iOS 在原生 `.sheet` 内容闭包中使用本端 `ESheet`。标准业务设置继续用 `.eBusinessSettingsSheet`。
- `EMacKit` 和 `EIosKit` 中用途相同的公开组件使用同一名称，例如 `EButton`、`EToggle`。新增组件前先查另一端已有入口，共同参数优先对齐名称与含义。平台独有的组件和参数按本端用途命名。
- 样式、尺寸、材质、输入方式与可访问性由各自平台产品维护，并按 `dwy-macos`、`dwy-ios` 的设计规范验收。涉及单端特性的调整在对应模块完成。

0.37.0 起单一专业版用 `EStoreKitPurchaseStore(configuration:)` 与 `EPurchaseStore(storeKitStore:)`。不要在双端重写商品加载、验签、恢复与续订监听。开发者选项和试用接入见 `references/ui.md`。

## 维护 AppleAppKit 版本时

仅在维护 AppleAppKit 源码仓库时适用：更新版本、Changelog 或创建/发布语义化 tag 前，对照上一发布 tag 检查本 Skill 与平台引用资料是否仍准确，覆盖公开产品/API、初始化/生命周期、权限配置、最低系统/工具链、废弃迁移及示例路径。需要同步的内容必须进入新 tag；无需更新时在该版本 Changelog 中记录“Skill 同步检查：无需更新”及具体依据。该检查不授权更新消费者依赖、推送/发布或修改全局 Skills。

## 在应用项目中使用

- macOS 标准设置使用本端 UI 模块的 `EBusinessStandardSettings` 和 `.eBusinessSettingsSheet`。项目提供命令、权益、帮助与反馈数据；独有页和 Debug 扩展通过公开入口插入。付费弹框使用 `EPaywallConfiguration` 的真实商品和 `EPurchaseStore`（0.18.x 及更早为 `MacPaywallStore`）的实时快照。完整接入见 `foundations/apple/Docs/Mac-Business-Kit.md` 与 `foundations/apple/packages/macOS/eplayground/Hosts/MacBusiness/`。

独立图标用 `EIcon("star")`。双端可使用带 `systemImage` 的动作、图文按钮和图标菜单。在 scene 根注入 `EControlTheme`，控件外观及菜单反馈沿用系统。Mac 的内容区尺寸档使用 `actionControlSize`；iOS 展示产品为 `EIOSPlayground`（0.16.0–0.18.x 名为 `DesignKitIOSPlayground`）。

项目内部仍为 App①、Features②、ProdBiz③、SharedKit④四层，产品 BusinessUI 属于②，平台业务适配属于③；AppleAppKit 的通用产品对应④。单端、双端的统一目录与生成入口见 `dwy-apple-architecture`，不因增加包而增加层级，也不在消费项目建立空 SharedKit 层锚点。

`ESharedKit` 提供权限状态。当前源码 iOS 链接并导入 `EIOSPermission`，macOS 使用 `EMacKit`。通过 `EPermissions` 请求权限，iOS 定位用 `EPermissions.location`，通知和设置跳转也需引入权限产品。接入已发布版本时先查该 tag 的 `foundations/apple/Docs/Permissions.md`。普通互联网、本地网络、所选文件和完整磁盘访问的机制不同，不套用统一授权 Bool；limited、restricted、provisional 和 unknown 必须保留。用途声明、entitlements、签名和业务恢复归宿主；设置跳转成功不代表授权成功。iOS 隐私权限按项链接 `EIOSPermission*`，不把全部权限框架默认引入应用。

先查项目 Package.resolved、实际 checkout 和已使用的产品；版本范围不是锁定版本。源码及示例只在与项目锁定版本一致时作为依据。

任务涉及 AppleAppKit 时，在确认 Package.resolved 和实际 checkout 后查询对应 GitHub 仓库的最新稳定 SwiftPM 标签，并报告当前版本、最新版本、主要变化、最低系统要求、兼容性和升级建议。只使用正式稳定标签，不把 beta、alpha 或 rc 当作最新稳定版本。

版本提示只提供选择，不暂停任务，也不自动修改 Package.resolved 或依赖版本。默认沿用项目当前版本继续处理；用户明确要求升级后，才更新依赖并执行本机编译、测试和受影响平台验收。无法访问上游仓库时说明未完成在线核对，不猜测版本。

**项目接入 AppleAppKit 产品后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 适用于 UI 组件、同步、权限、认证、购买、日志和缓存等。禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的页面、业务组件及模块。

### 页面 UI 的组件入口

已采用 E 系列 UI 的目标，自有页面、业务组件和基础组件统一使用 `E` + PascalCase。业务组件可组合现有 E 组件或实现产品特有交互。沿 View、内容闭包和修饰器核实真实调用，禁止仅靠类型别名或空壳隐藏原生 UI。系统协议要求的签名保持原名。

当前源码中，SwiftUI 菜单使用 `EDropdown` 或 `.eContextMenu`。AppKit 响应者必须返回原生菜单，或需要保留已有系统菜单项时，使用 `EAppKitMenu.make` 构造菜单。调用方负责已本地化标题、动作 target 和呈现位置，并持有 target 直到菜单关闭。

双端意见反馈（0.43.0 起）统一使用 `EFeedbackCenter(contacts:)`。从 macOS 0.41.0 的 `EFeedbackContacts` 迁移时，`EBusinessHelpSettings` 移除 `feedback`、`showFeedback`、`feedbackOptions`，与 `EHelpCenter` 共用 `contacts: [EFeedbackContact] = []`。空数组隐藏入口，非空按顺序每行一个动作。macOS 和 iPad 使用 popover，iPhone 使用 sheet。自定义入口时尾闭包只提供标签，不嵌套按钮。

优先用 `.email("help@example.com")`、`.discord(url)`、`.qqGroup("123456789")`、`.qq("123")`、`.wechat("AppSupport")`、`.telegram(url)`、`.github(url)`。邮件预填应用名和版本，不自动附日志。重复使用同一预设时用 `id:` 区分目标。自定义 `EFeedbackContact` 传唯一 ID，图标用 `image: Image(lucide: name)` 或应用资源 `Image("Asset")`。邮件用 `.email(address)`，固定链接用 `.open(url)`，复制用 `.copy(text)`，点击后异步解析链接用 `.openOnDemand`，返回 URL 或 nil，宿主不重复打开。
自定义分享入口用 `EPreparedExportFile.prepare(_:fileName:)`，同名数据隔离存放。服务读取结束、失败或取消后调用 `cleanUp()`，借用文件由原持有方管理。标准分享与另存继续用 `EFileActions(fileName:load:)`。

macOS 诊断分享（0.43.0 起）将 `EFileActions.logs(fileNamePrefix:)` 迁移为 `EFileActions.logs(appName:)`，传入实际应用名称。启动时用 `EAppLog.bootstrap(config:)` 配置应用独立日志目录。默认显示一个原生分享按钮。0.45.0 起，设置页 additionalRows 直接放入 `EFileActions.logs(appName: "Example", settingsTitle: Text("Diagnostics"))`，可传 `detail`。点击整行才生成归档并打开分享面板，无需在外层包按钮或设置行。ZIP 包含应用日志和 `diagnostics.json`，记录应用名称、版本、构建号、macOS 版本、硬件型号、芯片、总内存。接入已发布版本前先核对对应标签的接口。

从 0.26.0 起，`EHelpCenter` 的 HTTP 和 HTTPS 文档链接通过系统浏览器打开，FAQ 正文继续在帮助页展开。

0.40.0 起，双端 `ETabView` 内的系统标签项通过 `ETab` 声明。

macOS 0.45.0 起用 `EBusinessAboutSettings` 自动显示宿主图标、名称和版本。移除业务层重复的图标和名称，评分及链接照常注入。

应用日志使用 `EAppLog`，底层导出使用 `ELogExport`。macOS 诊断分享直接接入上述 `EFileActions.logs(appName:)`。0.40.0 起，独立的原文日志使用共享逻辑模块的 `ERotatingTextFile`，调用方创建专用目录并串行访问同一文件，负责归档读取与清理。禁止混放用户文件，文件名加任意扩展名都会被当作归档轮转或删除。

应用页面通过 `E` 组件和 `e` 修饰器构建 UI。要求覆盖文本、图片、布局容器、导航、列表、标签页、工具栏、菜单、弹窗、文件选择和进度指示等系统 UI，也覆盖按钮、输入、选择和反馈等交互控件。

1. 当前锁定版本有满足需求的 `E` 入口时，直接使用。
2. 缺少所需组合时，先用现有 `E` 组件组合成新的 `E` 组件。可跨产品复用的能力补入 AppleAppKit，绑定产品交互的组件放在项目 UI 层。
3. 现有 `E` 组件确实无法实现所需通用能力时，先由 AppleAppKit 薄封装对应的 SwiftUI、UIKit 或 AppKit 原生 API，页面再接入新入口。封装保留导航、焦点、输入、选择、取消和辅助功能等系统契约。通用主题、默认样式及平台差异由基础库维护，页面传入业务状态、文案和动作。
4. 原生窗口生命周期、第三方渲染宿主和系统类型签名可在各自的平台适配层直接使用。评审核对页面调用、封装的实际复用关系和原生行为。有现成的组件边界检查时，使用它验证新增调用。

锁定版本已提供系统入口时，文案和图片用 `ETextContent`、`EImage`，布局、导航、列表和标签页使用对应 `E` 容器，工具栏和原生 sheet 的承载可通过 `.eToolbar`、`.eSheet` 接入；需要统一 sheet 内容时用 `ESheet`。macOS 有语义样式的文本继续使用 `EText`。

### 产品结构（3.0.1）

应用链接 `EIosKit` 或 `EMacKit`，平台 Kit 再导出 `ESharedKit` 和图标模块 `ELucide`。图标资源随平台 Kit 打包，不单独链接 SwiftPM 产品。iOS 权限与同步按需另行链接。

只把无界面的逻辑下沉到 `ESharedKit`，禁止引入 SwiftUI、UIKit 或 AppKit。两端分别维护 Design、UI、布局、动效、交互与无障碍。同用途组件尽量对齐名称和通用参数，禁止跨平台依赖。Core 是底层，其他层可访问，Core 不反向依赖 UI 或业务。

| 产品 | 内容 | 谁链接 |
| --- | --- | --- |
| `ESharedKit` | 基础类型、日志、本地化、缓存、购买（`EPurchaseStore`）、认证核心与 Apple 登录、权限状态、`ESharedFile`、`EActionTask`、`SyncState` | 两端共享的纯逻辑包（如 ProdBiz） |
| `EMacKit` / `EIosKit` | 系统能力、权限说明、本端基础组件与业务组件（Mac 设置/购买/同步展示，iOS 登录流程/主题/语言选择）、权限说明 UI | App 与 Features |
| `ESync` | GRDB 离线同步（可选） | 需要同步的应用 |
| `EIOSPermission` | iOS 权限门面 `EPermissions` | 取消按场景链接，核对归档的用途说明与能力配置 |
| `EMacPlayground` / `EIOSPlayground` | 组件展示 | 开发工具 |

第三方 SDK 按能力归入平台 Kit 的 Core，共用逻辑放在 `ESharedKit` 对应功能目录。Google 登录由 `ESharedKit` 处理配置、令牌和回调，两端 Core 为 `EGoogleSignInProvider` 提供初始化入口，iOS 传 `UIViewController`，macOS 传 `NSWindow`。

升级时按 `foundations/apple/Docs/MIGRATION.md` 一次替换产品、导入和类型名，不保留旧入口。

### 各版本能力说明

- Mac UI 产品 0.10.0 起提供 `ePreventsSidebarCollapse`，用于 SwiftUI 原生分栏的侧栏内容。
- AppleAppKit 0.15.0 移除 macOS 的 `EToolPanel`。确认使用 `EAlert`；可缩放工具窗使用 `EToolWindow`。依赖面板行为的工具由宿主管理原生 `NSPanel`、内容、关闭策略与任务生命周期。
- `eWindowOverlay` 仅存在于 0.10.0 / 0.10.1，0.11.0 已移除。模态弹框改用 SwiftUI `.sheet` / `.alert` / `.confirmationDialog` 或 AppKit sheet，文件选择用 `EFileDialog`。迁移时删除宿主为页内弹框补的菜单禁用和事件监听阻断，按 sheet 重新验收键盘与焦点。

AppleAppKit 0.39.0 中，SwiftUI 提示、确认和错误统一挂载 `.eAlert`。确认时固定操作目标，错误用 `error: Binding<String?>`，关闭时清空。锁定旧版本的项目先核对可用 API。

团队新 iOS 项目通过 `EIosKit` 统一消费 UI 基础件，按 `dwy-ios` 装配应用。控件主题在 App/独立 scene 根装配，系统版本和通用材质差异留组件内部。导航、菜单、工具栏、提示和认证品牌控件经对应组件入口接入，底层保留平台契约。具体边界见 [组件选型与迁移](references/ui.md)，产品使用与示例查对应版本的 `foundations/apple/Docs/UI_FOUNDATION_IMPLEMENTATION.md`、`foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/`。

项目业务 UI 在 `BusinessUI/`（或既有同职责目录）按上述顺序组合或封装。`ProdBiz` 保持纯逻辑。业务服务和任务所有权通过值、Binding 与回调保持原有归属；自行封装的系统适配、交互和可访问性由项目负责验证。

按目标平台查 Package.swift、对应公开声明和 foundations/apple/README.md，再核对初始化、生命周期、系统版本与错误处理。找不到确切版本时查对应语义化 Git tag；不可用时说明缺口，不以默认分支替代。使用新产品或新增依赖遵守项目选择和授权，不擅自安装。

已采用 `EMacKit` 的项目，通用颜色、字号、间距和圆角读取本端主题。共享组件的系统版本适配留在基础组件内部；原生 `NSAlert`、文件选择器和工具窗口可作为组件内部实现，文件授权、危险操作、任务取消、权益和持久化仍属于业务。布局入口保留原生布局协商语义，产品导航和品牌几何继续由产品提供。

业务页面禁止出现以下写法，须改用对应共享入口（评审与自检按此清单逐项核对）：

| 禁止在业务页面直接写 | 改用 |
| --- | --- |
| `.font(.caption)`、`.font(.footnote)`、`.font(.headline)` 等系统字体；`.foregroundStyle(.secondary)`；`.font(.system(size:))` | `EText(_:role:tone:)` 或 `.eText(_:tone:)`，字体与颜色来自 `ETypography` 与 `ESemanticColors`（0.16.0 起） |
| 裸 `Button`、`Toggle`、`Picker`、`TextField`、`SecureField`、`Menu` | `EButton`、`EToggle`、`EDropdown`、macOS `ESearchField`（行内搜索）或 `EInput`、iOS `EInput`（密码传 `type: .password`）、`EDropdown` |
| 裸 `ProgressView` 与手写空态、失败态 | `EStateView`，macOS 用 `EProgress`，iOS 用 `ELoading`、`EProgress` |
| `NSOpenPanel`、`NSSavePanel` | `EFileDialog` |
| 手写 `busy` + `Task` + `defer` 复位来让按钮转圈、防连点 | `EButton` 直接传 `async` 动作（0.18.0 起）；多入口共享状态时仍用 `isBusy` |
| `NSPasteboard` / `UIPasteboard` 直接写入；`NSSharingServicePicker`、`UIActivityViewController` 包装 | `EPasteboard.copy`、`ECopyButton`。双端用 `EShareButton`（延迟内容用 `ESharedFile`，0.18.0 起） |
| `NSAlert`，以及 `.alert` 中手写错误文案 | AppKit `EAlert`、SwiftUI `.eAlert` |
| 无按钮短反馈 | 0.32.0 起使用 `EToast`、`EToastCenter` |

不支持的 AppKit 宿主能力（如特定 `NSToolbar`、`NSTableView` 或 `NSPanel` 配置）按页面 UI 的缺口规则封装。相关组件以所选版本的 `foundations/apple/Docs/Mac-Shared-Compositions.md` 与 `foundations/apple/Docs/Mac-Platform-Dialogs.md` 为准。

查到对应版本源码后：同步（`ESync`）查 `foundations/apple/Docs/SYNC_CORE.md` 与 `foundations/apple/packages/Shared/eplayground/Hosts/OfflineSync/`；Apple 登录、Google 登录和邮箱密码分别查 `foundations/apple/Docs/APPLE_AUTH.md`、`foundations/apple/Docs/GOOGLE_AUTH.md`、`foundations/apple/Docs/EMAIL_PASSWORD_AUTH.md` 与相应示例。具体文件是否存在以所选 tag 为准。

### 反馈组件选型

`EToast` 仅用于无按钮短反馈。当前 macOS 加载与进度统一使用 `EProgress` 或 `.eProgressView`，按 [macOS 进度选型](references/ui.md#macos-progress) 选择形态。持续信息和操作留在页面。先按[组件选型与迁移](references/ui.md)区分宿主、任务范围与确认要求。
