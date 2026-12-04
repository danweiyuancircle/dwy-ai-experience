---
name: dwy-harmony-development
description: 开发、排查或评审 HarmonyOS 6.0 的 ArkTS 与 ArkUI 时使用，覆盖四层模块落点、UIAbility 与 Navigation 页面开发、注释和临时代码标记。
---

# HarmonyOS 开发

以 HarmonyOS 6.0.0（API 20）为兼容和验证基线。开始前核对 `build-profile.json5` 的 `compatibleSdkVersion`、`targetSdkVersion`、实际 SDK、目标设备和状态管理版本。既有项目沿用已约定的兼容范围，使用高于最低兼容版本的 API 时按目标设备检查可用性。 [HarmonyOS 6.0 SDK 说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/overview-600/)

改 ArkUI 用 `hmos-arkui-develop-skill`，查纯 ArkTS 语言或 API 用 `hmos-arkts-knowledge-retriever`，调用 `@kit.*` 时按对应 Kit 查可用技能。缺少适用技能时查当前版本的官方文档，不自动安装。

用 Stage 模型的 UIAbility 承接系统入口与窗口，用 ArkUI Navigation 管理页面和返回。UIAbility 加载宿主 `@Entry`，由宿主持有 `NavPathStack`，功能页用 `NavDestination` 接入。普通单窗口应用推荐单 HAP、单 UIAbility、单根 Navigation，实际结构按业务场景选定。使用系统路由表时由目的页所在模块登记，装配层按名入栈。已有自定义路由的工程沿用项目路由。

写页面、服务或组件前，按 `dwy-harmony-architecture` 确认归属和依赖。新建或获准重整分包时，一个业务域集中在 `features/<业务域>`，同级 Feature 之间不互引。产品共用能力统一进入 `biz_foundation`，跨产品通用能力统一进入 `foundation`。两者各自只有一个 HAR，内部按职责建源码目录。

涉及页面职责、状态或 MVVM 时按需使用 `hmos-arkui-mvvm-pattern`。状态管理跟随项目现版本。复用组件或服务前，核对它的真实调用方及现有扩展点。

写或评审代码时读 [代码规范与注释](references/conventions.md)。官方技能没写、且本仓验证过的问题见 [踩坑](references/pitfalls.md)。

新增或调整应用资源时，按华为[资源分类与访问](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/resource-categories-and-access/)核对目录、限定词和引用方式，并沿用项目命名。变更模块时核对根构建配置、直接依赖声明和包锁，走项目现有 DevEco / Hvigor 构建入口。涉及导航时用目标设备验证进入和返回。
