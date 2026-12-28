---
name: dwy-macos
description: 开发、排查、评审或适配 macOS 应用时使用，涵盖设计规范、组件复用、窗口、菜单、键鼠、系统版本、Liquid Glass 和目标系统验证。
---

# macOS 开发

先核对 AppleAppKit 锁定版本。采用 4.0.0 及以上统一接口的项目，下拉只用 `EDropdown`，设置页用 `ESettingsGroup` 与 `ESettingsRow` 的语义工厂。按 `dwy-apple-appkit` 选择参数，禁止自行拼装行、箭头和分隔线。3.x 项目沿用锁定版本的接口。

5.1.0 使用 `ETabs` 管理标签，分段选择使用 `ESegmented`，默认高 36 pt。独立图标用 `EIcon("star")`，普通图片用 `EImage`。ESheet 提供标题栏操作尺寸，EItemGroup 和 EItemRow 提供分组选择列表，详见 `dwy-apple-appkit`。

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。

UI 尺寸统一使用 pt，包括布局、间距、圆角和自绘描边。禁止用 px 定义尺寸或按 `displayScale`、`backingScaleFactor` 反算线宽。自绘控件边框默认 1pt，复用主题。系统分隔线和焦点环由系统绘制。位图采样与导出分辨率不属于 UI 尺寸。

窗口主操作常驻，窄窗口将辅助操作收进更多菜单，导航标签独立放在导航位。

3.1.0 起，macOS 内容区图文菜单、按钮、输入框和搜索框默认共用 `theme.size.action`（36 pt），菜单式选择器同步最小布局高度。工具栏、纯图标菜单和拆分菜单保留原生尺寸。 原输入框默认 30 pt，保持旧高度可单独设置 `fieldHeight = 30`。自绘文字读取 `colors.text` 和 `colors.secondaryText`，浮层阴影使用 `colors.shadow`。

AppleAppKit 3.0.1 起，内容区文字与图文按钮共用主题样式，功能图标使用 Lucide SVG。窗口工具栏与浮动操作沿用原生外观。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。行悬停可显示操作组，键盘与 VoiceOver 也须能发现并执行这些操作。页面主次按钮、系统工具栏、持续选中态和专用控制按各自语义呈现。

### 权限、工作台与操作反馈

项目已接入或计划接入 AppleAppKit 时，按 `dwy-apple-appkit` 核对实际依赖、锁定版本和公开接口。

- 在功能使用时检查实际系统授权。系统允许时发起申请，拒绝后提供对应设置入口；返回应用时复查，取消或受限时结束等待。后台发现与重连共用状态，同一失败不循环打扰用户。
- 设备型产品围绕「添加设备 → 选择设备 → 操作设备」安排主窗口。侧栏保留设备与选中状态，当前设备的功能放在内容区，配对方式在添加设备时选择。登录启动使用用户可控制的系统登录项。
- 连接失败、保存结果等一次性反馈使用当前窗口或面板中的可访问软提示，重复操作也能再次显示。持续状态和可恢复操作留在对应控件；权限决策、覆盖或删除等需要用户选择的动作保留交互入口。

同时使用可用的 `dwy-swift`；涉及模块边界或公共代码时使用 `dwy-apple-architecture`。缺少其他 DWY Skill 时说明并按现有项目约定继续，不自动安装。按目标 SDK 和任务查找 Apple 官方 Skill，匹配但缺失时从官方来源安装、验证并读取；没有适用项时查官方文档。

开发前必须同时核对官方 Skill、可用 MCP、Xcode/CLI 与实际 macOS SDK；遵循 `dwy-swift` 的 `references/official-tooling.md`，即使该 Skill 未安装也不能省略四项核对。确认选中工具链、SDK、部署版本和目标架构，不能只读 Skill 或只看到构建成功就跳过核对。

新应用默认最低 macOS 26+，默认不为 macOS 15 及以下版本编写兼容实现或安排测试。先读取项目约定与实际 deployment target，现有项目不因启用 Skill 自动升级系统下限。新 API 按 SDK 与实际支持的运行时版本判断。

最低系统基线为 macOS 26.0：新应用及已明确迁移的项目须统一 App、扩展、测试目标的 `MACOSX_DEPLOYMENT_TARGET`、XcodeGen 的 `deploymentTarget` 与本项目 Swift Package 的 macOS 平台声明；同时更新当前支持说明。构建后回读 App 和扩展的 `LSMinimumSystemVersion` 及 Mach-O 的 `minos`，确认均不低于 26.0。macOS 26 已提供的 API 可直接使用，不为已停止支持的系统新增兼容分支；高于项目最低版本的 API 仍须判断可用性。

先核对项目约定、实际构建与发布配置，以及共享库调用方的架构要求。项目上下文没有明确架构要求时，默认仅支持 Apple Silicon `arm64`。只有上下文明确要求 Intel `x86_64` 时，才将 Intel 纳入实现、构建、发布和验证范围。现有项目已明确支持的架构继续按项目约定执行。

检查源码、二进制依赖、构建设置和发布产物与项目支持架构一致。实际运行和界面验收分别报告，未完成的验证明确标注，不能以交叉编译代替目标设备验证。

按需阅读 [窗口与系统外观](references/ui-adaptation.md)、[弹窗差异](references/presentations.md) 和 [macOS 踩坑](references/pitfalls.md)。界面变更先确定目标系统、窗口尺寸、键鼠和辅助功能验证；签名或启动通过不等于目标系统交互与视觉验收。

简短只读说明用锚定触发控件的 `EPopover`，点击外部由系统收起，不加“关闭”“知道了”或 ×。普通菜单和选值用 `EDropdown`。自定义浮层内单选完成后调用 `dismiss()`，多选、滑块等连续调整保持打开。需要明确确认时 SwiftUI 用 `.eAlert`，仅 macOS AppKit 需要原生返回码时用 `EAlert`。复杂表单用 `ESheet`。iOS 紧凑布局若适配为 sheet，按实际呈现提供退出路径，不能只依赖点击外部。

需要独占输入的弹框必须使用系统模态（`.sheet`、`.alert`、`.confirmationDialog`、AppKit sheet / modal），禁止用 overlay、ZStack 或透明拦截层在页面内叠加模拟模态；不给底页自绘蒙层或模糊。实现与评审弹框时按 [弹窗差异](references/presentations.md) 核对呈现方式、键盘和验收要求。

**菜单标题统一省略末尾的省略号。**

- 应用提供的菜单栏、状态栏、上下文菜单和应用内菜单均使用简洁标题，例如「设置」「编辑」「移除设备」「打开文件」。即使后续需要输入、选择或确认，各语言标题末尾也不加 `…` 或 `...`。
- 保留原有确认流程、快捷键和危险操作提示。系统自行生成的菜单项保持原样。

界面开发与评审同时遵循 `dwy-swift` 的图标视觉一致性、按钮语义与样式一致性、重复能力封装与复用要求；跨页面检查同类入口，不仅检查当前窗口。

涉及 UI、主题或组件抽取时，先读项目规范与[设计规范与组件复用](references/design-system.md)。优先复用满足需求的组件，产品特有组合放在业务 UI 层，不把个别产品的品牌或几何规格推广到其他项目。

macOS 单端与双端项目内部均按 App①、Features②、ProdBiz③、SharedKit④四层；BusinessUI 属于②，产品平台业务适配属于③，不增加第五层。新项目按 `dwy-apple-architecture` 的目录与依赖规则执行；只生成所选平台，追加另一端不搬已有壳或升级依赖。

发现可复用新坑先查重：只在 macOS 证实的放本 Skill；双端均有证据时将共通部分放 Swift Skill，保留平台差异。记录现象、范围、根因及证据、处理方法、验证状态和未验证项；未确认标记待验证，项目专属问题留项目内。修改共享 Skill 必须已有来源仓库授权。
