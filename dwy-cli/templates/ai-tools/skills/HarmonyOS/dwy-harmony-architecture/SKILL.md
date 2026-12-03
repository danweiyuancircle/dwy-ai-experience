---
name: dwy-harmony-architecture
description: 设计、开发或评审 HarmonyOS 的可复用组件与服务、跨域能力、模块边界和依赖方向时使用。覆盖现有能力复用、共享范围与 HAR/HSP 拆包决策。
---

# HarmonyOS 模块与依赖

先找同类组件、服务和基础库，再沿真实入口看调用方与依赖方向。涉及包或导航边界时，核对现有 entry、feature HAP、HAR、HSP 和路由。维护既有工程时沿用可用的结构。

分层、复用范围和拆包条件见 [模块与依赖](references/layering.md)。
