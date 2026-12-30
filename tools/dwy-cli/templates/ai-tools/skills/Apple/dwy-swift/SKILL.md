---
name: dwy-swift
description: 开发、排查或评审 Swift、SwiftUI 和 Apple 平台共享代码时使用；提供团队 Swift 规范、Apple 官方技能查找和共通问题处理。
---

# Swift 开发基线

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。

UI 尺寸统一使用 pt，包括布局、间距、圆角和自绘描边。禁止用 px 定义尺寸或按 `displayScale`、`backingScaleFactor` 反算线宽。自绘控件边框默认 1pt，复用主题。系统分隔线和焦点环由系统绘制。位图采样与导出分辨率不属于 UI 尺寸。

先确认任务范围、项目现有约定、调用方和实际 SDK；用户明确要求优先。阅读 [团队写法](references/conventions.md) 中与任务有关的部分；iOS 专属要求不套用到 macOS。架构、公共模块或抽取涉及 `dwy-apple-architecture` 时同时使用它；涉及 iOS / iPadOS 或 macOS 时分别使用 `dwy-ios` 或 `dwy-macos`。若其他 DWY Skill 未安装，说明缺口并按项目现有约定继续，不自动安装。

涉及界面时，按 `dwy-ui` 判断页面设计，按 `dwy-ios` 或 `dwy-macos` 核对平台行为。本 Skill 负责视图拆分、状态归属和 Swift 实现，纯逻辑模块保持无界面依赖。

涉及界面开发或评审时，必读团队写法中的「图标视觉一致性」「按钮语义与样式一致性」「重复能力封装与复用」；按实际界面并排、跨页面检查，不能以布局参数相同或编译通过代替验收。

每项 Apple 开发开始前，必须核对匹配的官方 Skill、可用 MCP、CLI 和实际 SDK，按 [官方能力与工具链核对](references/official-tooling.md) 执行；不能只检查 Skill 就跳过工具和 SDK。SwiftUI、App Intents 等具体技术找到来源可核实、适用的 Apple 官方 Skill 后，缺失时从官方来源安装并验证，再实际读取并使用；没有适用项时记录查找范围并使用 Apple 官方文档，不把第三方 Skill 冒充官方。

项目已接入或计划接入 AppleAppKit 时，按 `dwy-apple-appkit` 核对实际依赖、锁定版本和公开接口。未安装该 Skill 时以项目实际检出源码为准。

涉及弹窗、popover 或其锚点时读取 [弹层与锚点](references/presentations.md)，落实模态输入隔离、焦点与关闭行为，再读取对应平台 Skill 中的差异。

排查共通问题时读 [共通踩坑](references/pitfalls.md)。新增经验先查重，记录现象、适用平台和版本、根因与证据、处理方式、验证及未验证项；未证实的推断明确标记。仅单项目成立的经验留在项目中。共享 Skill 属于其来源仓库：只有已获授权才修改，否则在结果中提出候选；不擅自写全局配置。
