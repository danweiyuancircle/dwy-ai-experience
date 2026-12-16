---
name: dwy-ios-development
description: 开发、排查、评审或适配 iOS 26+、iPadOS 26+ 应用时使用，涵盖设计规范、组件复用、界面、系统版本、弹层、Liquid Glass 和目标设备验证。
---

# iOS 开发

接入 AppleAppKit 0.37.0 及以上的内购时，按 `dwy-apple-appkit` 的购买指南复用应用根的购买服务。仅在 Debug 开发者选项中使用 `EDeveloperUnlockRow(isOn:)` 绑定 `debugUnlockAll`。开启按终身买断解锁，关闭恢复真实权益。StoreKit 本地测试配置由独立测试方案加载，日常调试不默认绑定。

UI 尺寸统一使用 pt，包括布局、间距、圆角和自绘描边。禁止用 px 定义尺寸或按 `displayScale`、`backingScaleFactor` 反算线宽。自绘控件边框默认 1pt，复用主题。系统分隔线和焦点环由系统绘制。位图采样与导出分辨率不属于 UI 尺寸。

同时使用可用的 `dwy-swift-development`；涉及模块边界或公共代码时使用 `dwy-apple-architecture`。缺少其他 Skill 时说明并按现有项目约定继续，不自动安装。按任务使用 Apple 官方 Skill；没有适用项时查官方文档。

开发前必须同时核对官方 Skill、可用 MCP、Xcode/CLI 与实际 iOS SDK；遵循 `dwy-swift-development` 的 `references/official-tooling.md`，即使该 Skill 未安装也不能省略四项核对。确认项目选中的 Xcode、SDK、deployment target 和目标设备/runtime，不把本机装有 Xcode、MCP 配置存在或新版 SDK 能编译当作目标系统验证。

默认最低支持 iOS 26.0 和 iPadOS 26.0。新项目的 deployment target 设为 26.0，应用、扩展、测试宿主及项目自有包保持一致。现有项目先核对实际下限，低于基线时说明迁移范围，获得授权后再修改。达到基线的项目直接使用 iOS 26 API，更新的 API 按可用性判断。

系统回归默认覆盖 iOS 26 和当前最新支持的大版本。仅在功能存在明确系统差异时增加中间版本。iOS 18 及更早版本退出常规适配和回归。屏幕尺寸、可访问性及关键业务验证按改动范围执行。

在本机模拟器安装、更新或启动 Debug 应用时，使用 Apple 本地调试 Skill（`dwy-apple-local-debug`）选择并复用固定 QA 设备。

按需阅读：[布局与安全区](references/layout.md)、[系统外观与 Liquid Glass](references/appearance.md)、[弹窗和锚点](references/presentations.md)、[iOS 踩坑](references/pitfalls.md)。界面变更先确定受影响系统、屏幕尺寸、滚动和交互，再验证布局、可访问性与视觉；编译通过不等于设备验收。

界面开发与评审同时遵循 `dwy-swift-development` 的图标视觉一致性、按钮语义与样式一致性、重复能力封装与复用要求；跨页面检查同类入口，不仅检查当前页面。

团队新 iOS 应用默认接入 AppleAppKit 的 `EIOSUI`（0.18.x 及更早为 `DesignKitIOS`），使用已发布、精确锁定的版本，并在 App/独立 scene 根装配组件主题。涉及 UI 开发、设计规范、全局 token、主题或组件抽取时，先读取项目现有规范，再读 [设计规范与组件复用](references/design-system.md) 和 `dwy-apple-appkit`。项目已接入时，新增和修改的页面及业务组件必须直接使用实际版本中满足需求的公开组件，禁止手写等价 UI 和同功能包装。只有核实组件缺失或确实无法满足需求时，才在项目 UI 层补具体缺口，优先组合共享组件。既有项目按授权范围迁移，不擅自全量替换；不得把某个产品的品牌或几何规格直接变成所有 iOS 项目的要求。

iOS 单端与双端项目内部均按 App①、Features②、BizFoundation③、Foundation④四层；BusinessUI 属于②，产品平台业务适配属于③，不增加第五层。新项目使用统一生成器的 ios 或 apple 形态，按 `dwy-apple-architecture` 的目录与依赖规则执行；只生成所选平台，追加另一端不搬已有壳或升级依赖。

发现可复用新坑先查重：只在 iOS 证实的放本 Skill；双端均有证据时将共通部分放 Swift Skill，保留平台差异。记录现象、范围、根因及证据、处理方法、验证状态和未验证项；未确认标记待验证，项目专属问题留项目内。修改共享 Skill 必须已有来源仓库授权。
