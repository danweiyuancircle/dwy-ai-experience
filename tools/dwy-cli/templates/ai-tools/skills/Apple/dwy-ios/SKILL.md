---
name: dwy-ios
description: 开发、排查、评审或适配 iOS 26+、iPadOS 26+ 应用时使用，涵盖设计规范、组件复用、界面、系统版本、弹层、Liquid Glass 和目标设备验证。
---

# iOS 开发

设计页面时先明确业务任务，再查[组件选型与视觉规则](references/design-system.md)。整页模板可选。优先复用控件与容器，颜色、字体、圆角、间距、边框和状态反馈沿用所在平台的主题。布局、导航、信息顺序和操作组合由产品决定。独立窗口要传递同一套主题偏好。

**界面交付必检**

- 修改前找一个同平台同类页面或 Playground 示例，列出要复用的容器、行和操作控件。同层级的主次操作、危险态、禁用与加载反馈必须一致。
- 自绘区域使用 `@Environment(\.eControlTheme)` 的语义值。禁止复制默认数值、重复叠加卡片背景和内边距、用局部颜色或固定高度重画已有控件。确需例外时说明平台或业务原因与适用范围。
- 在 iOS Playground「主题与设计令牌」对照卡片和列表。检查窄屏、辅助字号和安全区，空间不足时降列或换行。图标操作保留至少 44 × 44 pt 的触控范围，主要操作必须可见或可通过系统菜单访问。
- 验收时核对浅色、深色、长文案和关键状态。切换布局须保留选择、筛选和编辑状态。交付说明实际检查项与未验证项。

AppleAppKit 5.1.3 使用 `ESegmented`、`EInput`、`EIcon("star")`、`EProgress` 和 `EShareButton`。已发布项目按锁定版本选用组件。

简短只读说明用锚定触发控件的 `EPopover`，点击外部由系统收起，不加“关闭”“知道了”或 ×。普通菜单和选值用 `EDropdown`。自定义浮层内单选完成后调用 `dismiss()`，多选、滑块等连续调整保持打开。需要明确确认时 SwiftUI 用 `.eAlert`，仅 macOS AppKit 需要原生返回码时用 `EAlert`。复杂表单用 `ESheet`。iOS 紧凑布局若适配为 sheet，按实际呈现提供退出路径，不能只依赖点击外部。

先核对 AppleAppKit 锁定版本。采用 4.0.0 统一接口的项目，下拉只用 `EDropdown`，设置页用 `ESettingsGroup` 与 `ESettingsRow` 的语义工厂。按 `dwy-apple-appkit` 选择参数，禁止自行拼装行、箭头和分隔线。3.x 项目沿用锁定版本的接口。

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。

AppleAppKit 3.1.0 起，输入框和搜索框默认跟随 `theme.size.action`，触控下限 44 pt。独立覆盖使用 `size.field` 与 `size.search`。自绘文字读取 `colors.primary` 和 `colors.secondary`，遮罩使用 `colors.scrim`。

项目已接入或计划接入 AppleAppKit 时，按 `dwy-apple-appkit` 核对实际依赖、锁定版本和公开接口。3.0.1 起功能图标使用 Lucide SVG，采用新版语义配色，保留 iOS 动态字体、触控尺寸与原生材质。

UI 尺寸统一使用 pt，包括布局、间距、圆角和自绘描边。禁止用 px 定义尺寸或按 `displayScale`、`backingScaleFactor` 反算线宽。自绘控件边框默认 1pt，复用主题。系统分隔线和焦点环由系统绘制。位图采样与导出分辨率不属于 UI 尺寸。

同时使用可用的 `dwy-swift`；涉及模块边界或公共代码时使用 `dwy-apple-architecture`。缺少其他 DWY Skill 时说明并按现有项目约定继续，不自动安装。按目标 SDK 和任务查找 Apple 官方 Skill，匹配但缺失时从官方来源安装、验证并读取；没有适用项时查官方文档。

开发前必须同时核对官方 Skill、可用 MCP、Xcode/CLI 与实际 iOS SDK；遵循 `dwy-swift` 的 `references/official-tooling.md`，即使该 Skill 未安装也不能省略四项核对。确认项目选中的 Xcode、SDK、deployment target 和目标设备/runtime，不把本机装有 Xcode、MCP 配置存在或新版 SDK 能编译当作目标系统验证。

默认最低支持 iOS 26.0 和 iPadOS 26.0。新项目的 deployment target 设为 26.0，应用、扩展、测试宿主及项目自有包保持一致。现有项目先核对实际下限，低于基线时说明迁移范围，获得授权后再修改。达到基线的项目直接使用 iOS 26 API，更新的 API 按可用性判断。

系统回归默认覆盖 iOS 26 和当前最新支持的大版本。仅在功能存在明确系统差异时增加中间版本。iOS 18 及更早版本退出常规适配和回归。屏幕尺寸、可访问性及关键业务验证按改动范围执行。

在本机模拟器安装、更新或启动 Debug 应用时，使用 Apple 本地调试 Skill（`dwy-apple-debug`）选择并复用固定 QA 设备。

按需阅读：[布局与安全区](references/layout.md)、[系统外观与 Liquid Glass](references/appearance.md)、[弹窗和锚点](references/presentations.md)、[iOS 踩坑](references/pitfalls.md)。界面变更先确定受影响系统、屏幕尺寸、滚动和交互，再验证布局、可访问性与视觉；编译通过不等于设备验收。

界面开发与评审同时遵循 `dwy-swift` 的图标视觉一致性、按钮语义与样式一致性、重复能力封装与复用要求；跨页面检查同类入口，不仅检查当前页面。

涉及 UI、主题或组件抽取时，先读项目规范与[设计规范与组件复用](references/design-system.md)。优先复用满足需求的组件，产品特有组合放在业务 UI 层，不把个别产品的品牌或几何规格推广到其他项目。

iOS 单端与双端项目内部均按 App①、Features②、ProdBiz③、SharedKit④四层；BusinessUI 属于②，产品平台业务适配属于③，不增加第五层。新项目按 `dwy-apple-architecture` 的目录与依赖规则执行；只生成所选平台，追加另一端不搬已有壳或升级依赖。

发现可复用新坑先查重：只在 iOS 证实的放本 Skill；双端均有证据时将共通部分放 Swift Skill，保留平台差异。记录现象、范围、根因及证据、处理方法、验证状态和未验证项；未确认标记待验证，项目专属问题留项目内。修改共享 Skill 必须已有来源仓库授权。
