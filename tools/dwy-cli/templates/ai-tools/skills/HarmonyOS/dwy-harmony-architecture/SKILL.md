---
name: dwy-harmony-architecture
description: 设计、开发或评审 HarmonyOS 6.0 工程的四层分包、模块命名、跨 Feature 协作与共享能力时使用。覆盖 UIAbility 与 Navigation 的装配及 HAP/HAR/HSP 选型。
---

# HarmonyOS 模块与依赖

先读[统一四层规范](references/architecture-layers.md)，按 App → Features → ProdBiz → SharedKit 判断职责和依赖。

以 HarmonyOS 6.0.0（API 20）为开发基线。先沿真实入口核对调用方、依赖和已有可复用能力。新建工程或获准重整分包时，按装配、功能、业务基础、通用基础四层组织。先判断业务场景、窗口和入口，再选择 HAP、UIAbility 与 Navigation 的数量。既有工程按职责映射，迁移范围以用户授权为准。

分层、复用范围和拆包条件见 [模块与依赖](references/layering.md)。
