---
name: dwy-android-architecture
description: 设计、开发或评审 Android 的模块分层、依赖方向或 MVP 页面架构时使用。
---

# Android 架构

应用项目必须先读[统一四层规范](references/architecture-layers.md)，按 App → Features → BizFoundation → Foundation 判断职责和依赖。

先检查项目实际结构、依赖方向、调用方和页面模式，不因启用本技能重建已有工程。需要模块边界时读 [分层与依赖](references/dwy-android-layering.md)，项目采用 MVP 或用户明确要求时读 [MVP](references/dwy-android-mvp.md)。按工程规模决定模块粒度。

历史资料中的 `dwy-android-core` 指 `dwy-android`；`dwy-android-layering` 和 `dwy-android-mvp` 指本 Skill 的对应资料。
