---
name: dwy-flutter
description: 开发、测试、排查、评审或适配 Flutter 应用、Widget、UI 主题、导航与目标平台时使用。
---

# Flutter 开发

## 开始前核对官方能力

开发前必须同时核对官方 Skill、可用 MCP、CLI 与实际 SDK，按下方工具路由执行；不能只读 Skill 就跳过其余三项。Flutter 的 iOS/Android 宿主还要核对 Xcode/Android SDK、项目最低版本和实际目标设备/runtime。

从当前环境和官方目录按任务查找 Flutter 或 Dart 专业能力。命中适用的官方 Skill 时必须读取正文与必要引用并实际应用。所需 Skill 未安装时从官方来源安装并验证，不顺带安装插件或连接服务。没有可核实的匹配项时说明缺口，查对应版本的官方文档并使用项目工具验证，不能宣称已执行该 Skill。

按 [官方工具与 Skill 路由](references/dwy-flutter-tooling.md) 选择具体入口。官方工作流决定如何开发、测试和诊断；下面资料补充团队和产品约束。用户已经选择的依赖不因官方示例使用另一库而被自动替换；安装与选版本仍遵循现有授权和依赖规则。

## 团队约束

- 新项目按 [基线与升级](references/dwy-flutter-ui-baseline.md) 核对工具链、独立 UI 包与验证范围。已有项目保留锁定版本，未经任务授权不自动升级。
- 先核对 Flutter/Dart SDK、锁文件、宿主平台和已有实现。用官方 CLI 创建、分析、测试和运行；新宿主用 `flutter create` 生成，不手拼原生构建工程。
- 新移动项目默认 iOS 18+、Android 10+（`minSdk = 29`）；`targetSdk` 与最低版本分开核实。既有项目不因使用 Skill 被擅自升级；插件提高最低版本必须说明影响。
- 模块分层、依赖方向与抽取使用 `dwy-flutter-architecture`；Dart 语言、异步和纯 Dart 包使用 `dwy-dart`；消费 DWY 自有基础包使用 `dwy-flutter-appkit`，不要求每次加载全部入口。
- 基础布局使用 Flutter SDK。页面复用项目已有组件和主题，避免手写等价界面或增加同功能包装。
- 不强制 Riverpod、Freezed、GoRouter 或某个 Mock 库。沿用项目已选方案，新依赖先选型；简单局部状态和简单模型可以用 SDK 能力。
- SDK 缺失、只有源码/静态检查、只有 Web 预览时，分别报告；不能宣称分析、测试、构建或移动端验收已通过。

## 按任务阅读

- 工具链、UI 迁移：[基线与升级](references/dwy-flutter-ui-baseline.md)
- 状态、生命周期、UI：[基础规范](references/dwy-flutter-core.md)
- 网络、异步与取消：按任务使用 `dwy-dart`
- 导航与深链：[路由](references/dwy-flutter-router.md)
- 单测、预览、真机：[验证](references/dwy-flutter-testing.md)
