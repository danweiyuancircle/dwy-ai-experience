---
name: dwy-flutter-appkit
description: 使用或排查 DWY 自有 Flutter、Dart 基础包、设计组件与平台适配包时使用。
---

# Flutter 自有基础包

本仓库 Flutter 包从 0.2.0 起使用 E 前缀，例如 EButton、EHttpClient。工作区内统一解析。独立应用使用 https://github.com/danweiyuancircle/dwy-ai-experience.git 的已发布 Git 标签（包名@版本），在 git 下用 path 指定远端包子目录，提交应用锁文件。接入示例见 foundations/flutter/README.md。不要依赖本机共享目录或浮动分支。

## 先确认项目实际使用的代码

首次封装团队基础包采用 Flutter 3.50.0 stable 和内置 Dart 3.14.0。新包声明 Dart 3.14 下限，依赖 Flutter 的包同时声明 Flutter 3.50 下限，纯 Dart 包不引入 Flutter。不保留更早版本的适配层。已有项目按实际锁定版本核对迁移范围。

逐包核对声明范围、实际来源和源码，不把整套基础包当作同一版本。先读 [版本与源码定位](references/version-resolution.md)：覆盖 hosted、Git、path、workspace、依赖覆盖及解析产物不一致的情况。同名同版本也可能是不同代码；Skill 更新不代表项目依赖已经升级。

本 Skill 与引用资料提供能力导航和接入检查点，不是任意旧版本的 API 保证。调用方式以项目实际解析源码中的 README、`lib/` 公开入口、pubspec、测试和示例为准；当前主干或在线最新示例不能替代实际依赖。缺少能力时先评估现有 API，确需升级再说明目标版本、差异及验证范围，未经任务授权不改依赖或 SDK。

## 按任务读取资料

| 需求 | 基础包 | 按需资料 |
| --- | --- | --- |
| 主题、组件、图片 | `dwy_design`、`dwy_image` | [界面与图片](references/design-images.md) |
| 网络、日志、偏好、安全存储、数据库 | `dwy_network`、`dwy_log`、`dwy_preferences`、`dwy_secure_storage`、`dwy_database` | [数据与基础服务](references/data-services.md) |
| 第三方登录 | `dwy_sign_in` | [登录凭据](references/authentication.md) |
| 商店内购 | `dwy_iap` | [购买与恢复](references/purchases.md) |
| 运行时权限、相册、系统选择器 | `dwy_permission`、`dwy_media` | [权限与媒体](references/permissions-media.md) |

这里只列查找入口，不代表项目版本已包含这些包，也不是已发布或已验收清单。

## 共同约束

- 采用 `dwy_design` 的 E 系列 UI 时，自有页面、业务组件和基础组件统一使用 `E` + PascalCase，Dart 文件名遵循语言规范。页面和业务 Widget 组合 E 组件，产品特有交互封装为 E 业务组件。不得直接拼装原生或第三方 UI。库提供的函数、框架生命周期和系统签名沿用原名，必要的底层实现收在专用 E 组件内。
- 按需依赖，不建立强制引入全部能力的聚合入口。无 UI 的 Flutter 插件仍可能依赖引擎和原生配置，不能当作纯 Dart。
- **项目接入自有基础包或 UI 库后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 适用于 `dwy_design` 组件以及网络、缓存、数据库等基础能力。禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的页面、业务组件及模块。
- 产品 schema、DTO、账户策略留在产品。UI 缺口处理见 `dwy-flutter`，架构归属使用 `dwy-flutter-architecture`。
- 新项目采用 `flutter` 下的 `dwy_design`、`dwy_image`，应用根使用 `EApp`。基础库统一管理 `liquid_glass_widgets`，不依赖独立 `cupertino_ui`。旧项目先验证实际解析出的包路径和版本。
- 区分包声明下限、项目开发版本和实测范围。Gallery 或 Preview 的较高要求不自动成为所有包的最低要求；改包下限时追踪消费方。

UI 示例从 `foundations/flutter/examples/component_gallery/` 查找，网络、日志、存储等非 UI 能力继续从 `foundations/flutter/packages/` 按需接入。平台配置和设备验收配合 `dwy-flutter`，纯 Dart 行为配合 `dwy-dart`。

## 维护基础包时

公开 API、初始化/生命周期、权限配置、平台或工具链下限变化时，同步检查本 Skill、相关引用资料和包 README；发布前按该包上一发布版本或提交对照实际差异，不假设所有包一起升版。只有发布历史可证明时才标注 API 的引入或移除版本；未发布内容不能标成已发布能力。此检查不授权更新消费者依赖、发布或修改全局已安装 Skills。
