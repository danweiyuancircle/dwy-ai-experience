# HarmonyOS 模块与依赖

先核对实际的 entry、已有 HAR / HSP、router_map 和调用关系。既有工程按职责对照，不改目录名，不因启用本技能拆模块或新建 UIAbility。路由表字段、`pushDestination` 和 `NavDestination` 约束用官方技能，这里不写第二份。

## 层是职责，不是包类型

| 层 | 职责 | 默认落点 |
| --- | --- | --- |
| ① 装配 | 窗口、唯一 Navigation、启动时注入 | entry 的 UIAbility 和唯一 `@Entry` |
| ② 功能 | 一个业务域的页面、页面状态、业务 UI | entry 内 `features/<域>/` 的 NavDestination |
| ③ 业务基础 | 本产品模型、协议、服务 | 单 HAP 时放 entry 的非 UI 目录 |
| ④ 通用基础 | 换一个产品仍能拿走 | 没有第二个产品不建 |

`features/` 是源码目录。`module.json5` 的 `type: feature` 表示特性 HAP，安装时机由 `deliveryWithInstall` 决定。

## 默认形态：一个 UIAbility，一条 Navigation

```text
entry/src/main/ets/
  entryability/EntryAbility.ets   # ① 只 loadContent 宿主页
  pages/Index.ets                 # ① 唯一 @Entry，只放 Navigation
  features/<域>/                  # ② 该域的 NavDestination，不互相引用
  biz/                            # ③ 非 UI。没有第二个消费者时不另建模块
entry/src/main/resources/base/profile/router_map.json
entry/src/main/module.json5
```

- UIAbility 不 import 功能页，不持有页面状态。功能页通过宿主导航进入。使用系统路由表前核对目标 API（API 12 起）和项目现有路由。
- 一个业务域一个目录，域内页面和状态放一起。不按每个页面拆包。
- 功能目录之间不引用对方的页面或状态。跨域由宿主编排，或通过 ③ 的协议。
- 不为页面增加第二个 UIAbility，也不为了分目录去建 feature HAP。

已有 feature HAP 时，先核对安装配置和现有入口。按需分发的包需在使用其页面前确认模块可用。因独立窗口、系统入口等需求保留独立 UIAbility 时，沿用对应的生命周期和导航边界。

## 依赖

HAP、HSP、HAR 都可以依赖 HAR 和 HSP。依赖仍只能向下：装配依赖功能和业务，功能不依赖装配，业务基础不依赖页面。

- HSP 可以依赖其他 HSP 和 HAR，不依赖 HAP。HAP 依赖 HSP，HSP 随这个 HAP 安装。
- HAR 可以依赖 HAR 和 HSP。HAR 一旦依赖 HSP，就只能在本应用内共享，不能发到二方或三方仓。
- HAR 和 HSP 不能循环依赖，也不能把依赖传上去。HAP 依赖 HSP1、HSP1 依赖 HSP2 时，HAP 不会自动得到 HSP2；要用就必须自己声明。
- 多个 HAP 或 HSP 共用同一份代码和资源时用 HSP，避免 HAR 被各包再拷一份。
- ③ 不引用 Navigation、UIAbility 和具体页面。平台能力由 ① 注入。
- 跨仓基础库用锁定版本，不写本机绝对路径。

## 复用范围与拆包

- 新增前查同类入口、现有组件和服务、已接入的团队基础库。能直接用就复用，有差异先看已有扩展点。
- 同域多页面共享的组件和流程留在域内。同产品跨域共享的非 UI 模型、规则和服务放业务基础。跨产品抽取通用能力时，由调用方提供产品规则和配置。
- 抽取后让实际调用方接入同一实现，核对依赖方向和原入口行为。业务逻辑应能脱离 UI 验证，单 `entry` 内可通过目录和依赖边界做到。

有实际跨模块消费需求时再选包类型。

| 要共享的内容 | 包 |
| --- | --- |
| 资源、业务组件，且多个 HAP 不能各打一份 | HSP，仍属 ② |
| 模型、协议、服务 | HAR，属 ③ |
| 换产品仍能拿走的通用能力 | 跨仓 HAR，属 ④ |

跨产品发布的 HAR 可提供业务无关的通用组件。产品页面、业务状态和宿主导航由调用方管理。本应用内共享的 HAR 可以在目标 API 支持时通过系统路由表向宿主提供 `NavDestination`，不声明 `pages`。不为「可能复用」提前建空 HAR、空 HSP 或名为 Foundation 的模块。拆包不增加第五层，也不把页面改成新的 UIAbility。
