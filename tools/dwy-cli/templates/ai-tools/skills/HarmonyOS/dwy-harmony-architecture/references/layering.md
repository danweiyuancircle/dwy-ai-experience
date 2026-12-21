# HarmonyOS 模块与依赖

以 HarmonyOS 6.0.0（API 20）为开发基线。先核对入口、现有模块、路由表和调用关系。本规范用于新建工程以及获准重整分包的项目。日常维护按职责映射现有模块，目录迁移、拆包和改名须在任务授权范围内。

## 四层分包

| 层 | 模块 | 职责 |
| --- | --- | --- |
| ① Assembly 装配层 | `app/entry`，主入口 HAP | 应用入口、窗口、导航栈管理、服务注入和跨 Feature 编排 |
| ② Features 功能层 | `features/<业务域>`，每个业务域一个 HAR | 页面、页面状态、该域独有的模型、接口与业务流程 |
| ③ BizFoundation 业务基础层 | `biz_foundation/`，一个 HAR | 同一产品的多个 Feature 共用的业务模型、协议、规则和服务 |
| ④ Foundation 通用基础层 | `foundation/`，一个 HAR | 跨产品复用的日志、网络、缓存、权限、网页容器和通用钩子 |

`biz_foundation/` 和 `foundation/` 直接作为模块根目录。内部用 `src/main/ets/` 下的目录区分能力，各模块从自己的 `Index.ets` 导出公共接口。新增日志、权限或会话等能力时，在所属模块内部组织源码。

`features/` 下直接使用小写业务域名，例如 `features/store` 对应模块 `store`。模块目录末级名、根 `build-profile.json5` 的 `modules[].name`、`module.json5` 的 `module.name` 和 `oh-package.json5` 的 `name` 保持一致。`modules[].srcPath` 填写相对工程根目录的模块路径。

## 依赖方向

| 调用方 | 直接依赖 |
| --- | --- |
| `entry` | 它装配的 Feature、`biz_foundation`、`foundation` |
| 任一 Feature | `biz_foundation`、`foundation` |
| `biz_foundation` | `foundation` 的非 UI 能力 |
| `foundation` | 系统 SDK 和所需通用依赖 |

- 同级 Feature 之间禁止声明依赖或导入对方的页面、状态、模型和实现。跨 Feature 导航由 `entry` 编排；跨域协作通过 `biz_foundation` 的共享协议，由装配层注入实现。
- `biz_foundation` 不引用页面、导航和 UIAbility。`foundation` 不引用任何产品模块、业务模型或产品路由。
- 谁使用就由谁在 `oh-package.json5` 声明直接依赖。跨仓依赖使用锁定版本，工程内的本地依赖使用相对路径。

## UIAbility 与 Navigation 装配

页面采用 Stage 模型的 UIAbility 与 ArkUI Navigation。UIAbility 负责系统入口和对应窗口的生命周期，加载宿主 `@Entry`。宿主持有 `Navigation` 的 `NavPathStack`，装配 Feature 提供的 `NavDestination`。页面状态留在所属 Feature，通用窗口装载基类和目的页的显示、隐藏、返回钩子归 `foundation`。

单 HAP、单 UIAbility、单根 Navigation 是普通单窗口业务的推荐结构。实际数量由业务场景决定。根据窗口、系统入口和任务生命周期划分 UIAbility 与导航宿主，根据独立安装和分发需求选择 HAP 结构。 [华为模块化设计](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-modular-design/)

采用系统路由表时，目的页所属模块声明自己的 `router_map.json`，由装配层在对应的宿主栈中按名导航。使用自定义路由的既有工程沿用现有入口。 [华为跨包路由](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/arkts-navigation-cross-package/)

## 复用归属

- 先核对真实调用方。同一个业务域的多个页面共用的模型、请求、组件和流程留在该 Feature。已有多个 Feature 使用的产品业务落到 `biz_foundation`。
- 通用 ArkWeb 容器在 `foundation/src/main/ets/web` 内实现，复用模块内的日志和错误处理。多个 Feature 共用的网页业务规则，如产品会话或链接解析，放在 `biz_foundation`。业务专属的网页入口、跳转和交互留在相应 Feature。
- 提取后让实际调用方接入同一实现，检查边界、失败路径和原入口行为。

## 鸿蒙包类型

`features/` 内的 HAR 随 entry HAP 构建。有独立 Ability 的功能可评估鸿蒙 `type: feature` 的特性 HAP，并核对 `deliveryWithInstall`。已有宿主窗口内的能力需要按需加载时，可评估 HSP，核对目标 SDK、安装与页面进入条件。

HAP 可依赖 HAR 或 HSP。HAR 和 HSP 支持声明对其他共享包的直接依赖，禁止循环依赖。需要跨应用分发的 HAR 保持独立于应用内 HSP。模块变更后核对根构建配置、各模块清单、直接依赖和锁文件，再构建默认 HAP 验证装配。
