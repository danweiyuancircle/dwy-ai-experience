---
name: dwy-apple-architecture
description: 设计、开发、排查或评审 iOS、macOS 的模块架构、依赖方向、共享基础库及代码抽取时使用。
---

# Apple 架构与复用

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。按 `dwy-apple-appkit` 的商品与权益指南验收。

单一专业版接入 AppleAppKit 0.37.0 及以上时，按 `dwy-apple-appkit` 的购买指南配置 `EPurchaseConfiguration`。应用根持有一个 `EStoreKitPurchaseStore`，设置与付费墙共用该实例。应用负责商品 ID、试用规则和功能门槛，基础库负责验签、购买、恢复和订阅更新。主应用与扩展用 `EPurchaseAccess` 计算权限，只共享真实购买记录和期限。

同时使用可用的 `dwy-swift` 和受影响的平台 Skill；缺少时按现有项目约定继续，不自动安装。先检查项目结构、已有基础库、调用方和依赖边界；不因启用 Skill 重建现有工程。

需要分层与依赖判断时读 [分层与依赖](references/layering.md)，需要共用或抽取时读 [共享与抽取](references/extraction.md)，遇到架构问题读 [架构踩坑](references/pitfalls.md)。iOS、macOS 与双平台内部均为四层：App 装配、Features 功能、BizFoundation 业务基础、Foundation 通用基础。BusinessUI 属于功能层，产品平台适配属于业务基础层，目录或包增加不新增层级。新项目通过 `foundations/apple/scripts/new-app.sh --platform ios|macos|apple` 生成；既有项目先尊重实际架构，若与团队规范冲突，说明影响并在授权范围内处理。

系统版本、支持架构和回归范围分别以 `dwy-ios`、`dwy-macos` 为准，本 Skill 不重复定义平台约束。共享库按调用方要求决定支持范围；现有项目先核对实际 deployment target、架构和项目约定，不因启用 Skill 自动修改工程配置。针对当前任务查找适用的 Apple 官方 Skill；缺失时使用官方文档。目标平台和 SDK 版本决定 API 可用性。
