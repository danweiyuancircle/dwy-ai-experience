---
description: Android 四层模块与依赖方向（app / features / biz-foundation / foundation）；Gradle Version Catalog 根锁定第三方版本
paths:
  - "**/*.kt"
  - "**/*.java"
  - "**/*.gradle"
  - "**/*.kts"
  - "**/libs.versions.toml"
  - "**/settings.gradle"
---

# Android 四层架构与依赖

适用于多模块 Android 应用。注释 / 命名 / AppCompat 见 `dwy-android-core`。页面 MVP 与业务 Base 见 `dwy-android-mvp`。本文件只管**Gradle 模块层、引用边、版本写在哪**。模块**内部** Java 包仍按功能聚合（见 `dwy-android-core`「包组织」）。

新项目按职责分层，按需拆模块。未拆模块的存量**不回溯拆包**；新增模块必须按本文件落层。

单壳项目**不建** PlatformFoundation。

---

## 一、层名（冻结）

层名与允许的依赖见[统一四层规范](architecture-layers.md)。模块可以叫 `:app`、`:biz-foundation`，文档可写「本仓 `:layer-infra` = Foundation」。**禁止**把 `Domain` / `infra` / `core` 当层名。

业务内聚：一个业务域 = `:features:<name>`。域内 Activity / Presenter（或本仓对等角色）/ Repository 聚在该模块。禁止全局 `activities/` / `presenters/` 模块（本仓已经那样切的，跟本仓）。

产品共享的 `BaseActivity` / `BaseFragment` / `BaseDialog` 属于 Features 的公共 UI，可放在 `:features:business-ui`。业务域可使用公共 UI，公共 UI 不依赖具体业务域。详见 [MVP](dwy-android-mvp.md)。

---

## 二、依赖边（强制）

| 谁 | 允许 project 依赖 | 禁止 |
|---|---|---|
| `:app` | `:features:*`、`:biz-foundation`、`:foundation` | 在 Application 中编写业务规则 |
| `:features:orders` | `:biz-foundation`、`:foundation`、公共 UI | 其他业务域、`:app` |
| `:biz-foundation` | `:foundation` | Feature / app |
| `:foundation` | 无 project 下层 | 业务模型、Feature |

**Feature 互引为零。** 跨域跳转只走 `:app`。跨域只许：升到 `:biz-foundation`；Feature 依赖 `biz-foundation` 里的接口，由 app 注入；壳编排。

直接使用通用工具的模块自行声明 `implementation`，无需通过业务模块转发。

```gradle
// features/orders/build.gradle
dependencies {
    implementation project(':biz-foundation')
    implementation project(':foundation')
    implementation libs.okhttp
}
```

```gradle
// 禁止
implementation project(':features:inventory')
implementation project(':app')
```

---

## 三、分包树

以下示例按实际需要建包，已由外部库提供的能力无需创建本地模块。

```
:app                              # App
:features:orders                  # Features
:features:inventory
:biz-foundation                   # BizFoundation（鉴权、跨域协议放这个模块里面）
:foundation                       # Foundation（Http / Log / 进程工具）
```

```
app/
features/
  orders/
  inventory/
biz-foundation/
  src/main/java/.../bizfoundation/auth/
foundation/
  src/main/java/.../foundation/http/
gradle/libs.versions.toml
settings.gradle
```

`settings.gradle` include 上述模块。鉴权不是独立层，是 `:biz-foundation` 内的包。

---

## 四、Monorepo 版本（强制）

第三方版本号**只**出现在 `gradle/libs.versions.toml`。模块用 `libs.xxx`。内部模块 `project(':x')`。选哪个版本走 skill `dwy-tech`。

存量若仍用根 `config.gradle` 的 `ext`，视为同一 catalog，禁止再在子模块写版本。

```toml
# gradle/libs.versions.toml
[versions]
okhttp = "4.12.0"

[libraries]
okhttp = { module = "com.squareup.okhttp3:okhttp", version.ref = "okhttp" }
```

```gradle
// features/orders/build.gradle
dependencies {
    implementation project(':biz-foundation')
    implementation project(':foundation')
    implementation libs.okhttp
}
```

禁止 feature 模块 `implementation 'com.squareup.okhttp3:okhttp:4.12.0'`。

---

## 五、检查清单

| 检查项 | 严重 |
|---|---|
| 新增代码职责不清或依赖方向违反四层规范 | 高 |
| Feature `implementation` 另一业务域或 `:app` | 高 |
| Feature 绕过已有产品鉴权或业务客户端 | 高 |
| 开机链 / 业务编排写在 `:app` 的 Presenter | 高 |
| 产品页面基类放在 `:foundation` 或 `:biz-foundation` | 高 |
| 子模块写死第三方坐标版本 | 高 |
| `Domain` / `infra` / `core` 当层名 | 中 |
