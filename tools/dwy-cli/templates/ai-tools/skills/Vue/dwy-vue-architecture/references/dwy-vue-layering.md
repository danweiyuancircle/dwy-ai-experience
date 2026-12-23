---
description: Vue 四层分包与依赖方向（App / Features / BizFoundation / Foundation）；pnpm catalog 根锁定第三方版本
paths:
  - "**/*.vue"
  - "**/*.ts"
  - "**/package.json"
  - "**/pnpm-workspace.yaml"
---

# Vue 四层架构与依赖

适用于采用团队四层架构的 Vue 3 pnpm workspace。通用组件与路由开发见 `dwy-vue`，采用团队技术栈时再查 `dwy-vue-stack`。

单壳项目**不建** PlatformFoundation。

---

## 一、层名（冻结）

层名与允许的依赖见[统一四层规范](architecture-layers.md)。目录 / 包可以叫 `apps/web`、`packages/biz-foundation`，文档可写「本仓包名 X = Foundation」。**禁止**把 `Domain` / `infra` / `core` 当层名。

业务内聚：一个业务域 = `packages/features/` 下的一个包。域内 `api.ts` / `store.ts` / `types.ts` / `route.ts` / `views/` 聚在一起。禁止全局 `views/` `stores/` `api/`。

项目专用、绝不跨项目的页面可放 `apps/web/src/features/`，**依赖边与 `packages/features/*` 相同**：禁止互引，可直接使用 Foundation 的通用组件。

---

## 二、依赖边（强制）

| 谁 | 允许依赖 | 禁止 |
|---|---|---|
| `apps/web` | `features/*`、`biz-foundation`、`foundation` | 业务计算写在壳里 |
| `@acme/orders` | `@acme/biz-foundation`、`@acme/foundation`、catalog 第三方 | `@acme/inventory`、`@/` 宿主路径 |
| `@acme/biz-foundation` | 仅 `@acme/foundation` | `apps/web`、任何 Feature |
| `@acme/foundation` | catalog 第三方 | 任何业务包、Vue Router 业务路由 |

**Feature 互引为零。** 跨域只许三种：升到 `biz-foundation`；Feature 导出工厂 / Options，由 `apps/web` 注入回调；壳编排两个页面。

可复用 Feature **禁止** `import { useXxxStore } from '@/stores/...'`。宿主 store 由 `apps/web` 经 Options 传入。

```ts
// 合法：packages/features/orders 只认端口，不 import inventory
export interface StockPort {
  /** 扣库存。实现由 apps/web 注入。 */
  deduct(sku: string, qty: number): Promise<void>
}
```

```ts
// 禁止
import { useInventoryStore } from '@acme/inventory'  // Feature → Feature
import { useAuthStore } from '@/stores/auth'         // 可复用 Feature → 宿主
```

---

## 三、分包树

以下示例按实际需要建包，已由外部库提供的能力无需创建本地模块。

```
apps/
  web/                            # App
    src/
      main.ts
      router.ts
      stores/                     # 宿主 session，不放业务规则
packages/
  features/                       # Features
    orders/
      package.json
      src/
        api.ts
        store.ts
        types.ts
        route.ts
        views/
    inventory/
  biz-foundation/                 # BizFoundation
    src/
      auth/                       # 内容：跨 Feature 鉴权，不是一层
      protocols.ts
  foundation/                     # Foundation
    src/
      http.ts
      format.ts
pnpm-workspace.yaml               # catalog 只在这
pnpm-lock.yaml
```

禁止把 `orders`、鉴权、http 工厂平铺在 `packages/` 根上，否则层不可见。

```yaml
# pnpm-workspace.yaml
packages:
  - apps/*
  - packages/features/*
  - packages/biz-foundation
  - packages/foundation
```

---

## 四、Monorepo 版本（强制）

第三方版本号**只**出现在 `pnpm-workspace.yaml` 的 `catalog`。子包用 `"catalog:"`。内部包 `"workspace:*"`。选哪个版本走 skill `dwy-tech`。

```yaml
# pnpm-workspace.yaml
catalog:
  vue: 3.5.13
  axios: 1.7.9
```

```json
{
  "name": "@acme/orders",
  "dependencies": {
    "vue": "catalog:",
    "@acme/biz-foundation": "workspace:*",
    "@acme/foundation": "workspace:*"
  }
}
```

禁止子包 `"vue": "^3.5.13"`。禁止每个 Feature 各自锁 axios 版本。

---

## 五、检查清单

| 检查项 | 严重 |
|---|---|
| 新增代码职责不清或依赖方向违反四层规范 | 高 |
| Feature `package.json` 依赖另一 Feature | 高 |
| 可复用 Feature import `@/stores/*` | 高 |
| Feature 绕过已有产品鉴权或业务客户端 | 高 |
| 子包写死第三方版本（不用 `catalog:`） | 高 |
| `Domain` / `infra` / `core` 当层名 | 中 |
