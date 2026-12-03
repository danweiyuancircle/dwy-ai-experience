---
name: dwy-harmony-development
description: 开发、排查或评审 HarmonyOS ArkTS 与 ArkUI 时使用，重点约束注释、临时代码标记和单 UIAbility 的页面装配。
---

# HarmonyOS 开发

先看项目实际 SDK、目标设备 API、状态管理版本，以及 entry 里已有的 UIAbility 和 Navigation。改 ArkUI 用 `hmos-arkui-develop-skill`，查纯 ArkTS 语言或 API 用 `hmos-arkts-knowledge-retriever`，调用 `@kit.*` 时按对应 Kit 查可用技能。缺少适用技能时查当前版本的官方文档，不自动安装。

新建单窗口工程默认一个 UIAbility，只 `loadContent` 主 `@Entry`，由宿主提供主 `Navigation`。功能页由宿主导航装配，UIAbility 不持有页面状态。目标设备为 API 12 或以上且项目采用系统路由表时，通过 `router_map.json` 登记 `NavDestination` 并按名入栈。低版本和已有自定义路由的工程沿用项目路由。

涉及页面职责、状态或 MVVM 时按需使用 `hmos-arkui-mvvm-pattern`。状态管理跟随项目现版本。新增或改造可复用的组件、服务或跨域能力，以及变更模块边界时，使用 `dwy-harmony-architecture`，先核对现有调用方和可复用实现。

写或评审代码时读 [代码规范与注释](references/conventions.md)。官方技能没写、且本仓验证过的问题见 [踩坑](references/pitfalls.md)。

新增或调整应用资源时，按华为[资源分类与访问](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/resource-categories-and-access/)核对目录、限定词和引用方式，并沿用项目命名。完成后走项目现有 DevEco / Hvigor 构建入口，涉及导航时用目标设备验证进入和返回。
