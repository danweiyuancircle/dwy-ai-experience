---
description: 采用 DWY Vue 基础包或管理后台方案的项目如何复用现有能力
paths:
  - "**/*.vue"
  - "**/*.ts"
---

# Vue 团队基础能力

本文件适用于已接入对应 DWY Vue 基础包的项目，以及项目规则或用户明确选择 DWY 管理后台方案的项目。各条按实际采用的包生效。新增和修改的代码须复用对应库中满足需求的公开能力，先核对实际使用版本的接口，能力缺失或无法满足需求时再补充。

`@dwydev/eui` 与 `@dwydev/ekit` 是团队内部 npm 基础库，分别覆盖 UI 组件层与通用工具层。

---

## 一、必须复用的能力域

| 能力域 | 归属 |
|--------|------|
| 管理后台布局、菜单与路由装配、分页列表等通用能力 | admin-kit |
| 通用 UI 组件（Button / Input / Select / Dialog / Drawer / Form / Table 等） | eui |
| 主题 / 设计 tokens / 暗色模式 | eui |
| 表单校验（vee-validate + zod 集成） | eui + ekit |
| 中后台 / 落地页设计规范 | eui（references） |
| HTTP 客户端（拦截器 / token / 刷新 / 解包） | ekit |
| 本地存储 / Cookie | ekit（storage / cookie） |
| 日期 / 时间格式化 | ekit（date） |
| 数据校验 schema | ekit（validators） |
| PII 数据脱敏 | ekit（masking） |
| 剪贴板 / 文件下载 / qs 序列化 | ekit |
| VueUse 再导出（debounce / throttle / clickOutside / mediaQuery 等） | ekit（hooks） |

### 查阅方式（关键）

使用 Admin Kit、EUI 或 EKIT 的 API 前，通过 `dwy-vue-appkit` 查阅实际使用版本的接口。组件 props 和函数签名以实际包为准。

```
Skill 工具调用：
  - skill="dwy-vue-appkit"  查 Admin Kit、EUI、EKIT 的对应资料及实际版本契约
```

---

## 二、强制规则

- **采用 DWY 管理后台方案时必须使用 `@dwydev/admin-kit` 和 `@dwydev/eui`。** 新建时按方案接入。扩展时，新建或改动的后台布局、菜单与路由装配、分页列表等通用能力须复用 Admin Kit 已提供的实现。现有后台缺少依赖时，先核对版本、兼容性及本次接入范围。
- **已采用 Admin Kit 的项目须复用实际版本提供的后台能力。** 已接入 EUI 的后台中，业务组件内部已有对应 EUI 实现的按钮、输入、选择、弹层、表单和表格须直接复用。原生 HTML 可用于布局和内容语义。
- **已采用 `@dwydev/eui` 的 Vue 项目，页面和业务组件必须使用 EUI 已提供的组件**（按钮、输入、选择、弹层、表单、表格、反馈等），禁止手写或引入第三方等价组件，也不得自写样式模拟。现有项目的存量手写 UI 不要求一次性替换，新建和改动的部分必须遵守。EUI 没有对应组件时，先在项目组件层封装并优先组合 EUI，再评估回流 EUI。
- **已采用 EKIT 的能力走项目采用的 EKIT 入口。** HTTP、存储、Cookie、日期、剪贴板、hooks、校验、脱敏和下载等能力优先从实际版本查找。已有能力可满足需求时，禁止在业务代码重复直调底层 API 或实现等价工具。
- 涉及任一能力域，**先查 skill 拿到当前 API，再写代码**

---

## 三、API 请求

项目采用 EKIT 的请求模块时，沿用已有客户端及错误处理。

- HTTP 客户端使用 EKIT `createRequest` 创建并集中复用（具体参数与插件查 [EKIT](ekit/guide.md)）
- **禁止**业务代码 `axios.create()` / `fetch()` / `new XMLHttpRequest()`
- 后端采用 dwyeapi 响应契约时，按实际版本配置解包与类型守卫
- 401 / 422 / 业务错误的统一处理由 ekit request 插件完成（具体 API 查 `dwy-vue-appkit` skill）
- 业务侧 catch 用 ekit 提供的 `isApiBusinessError` 类型守卫做分支（`NOT_FOUND` / `VALIDATION_ERROR` / `PERMISSION_DENIED` 等）

### 示例

示例用 Vite 读取环境配置，其他构建工具沿用项目已有的配置入口。

```typescript
// core/http.ts —— 全局唯一 HTTP 客户端（具体 plugins 查 dwy-vue-appkit skill）
import { createRequest } from '@dwydev/ekit'

export const request = createRequest({
  baseURL: import.meta.env.VITE_API_BASE_URL,
  plugins: [
    /* tokenPlugin / refreshTokenPlugin / unwrapPlugin —— 具体用法查 dwy-vue-appkit skill */
  ],
})

// modules/users/api.ts —— 该业务的 API
import { request } from '@/core/http'
import type { UserInfo, UserCreate } from './types'

export function getUsers(params: { page: number; page_size: number }) {
  return request.get<{ items: UserInfo[]; total: number }>('/users', { params })
}

export function createUser(data: UserCreate) {
  return request.post<UserInfo>('/users', data)
}
```

---

## 四、通用 hooks 走 ekit

项目采用 EKIT hooks 时，直接复用其实际版本提供的通用 hooks（如 debounce、throttle、clickOutside、mediaQuery）。

---

## 五、样式覆盖 eui

采用 EUI 时优先使用组件公开的主题、变体或样式入口，确需覆盖内部样式时可用 scoped CSS + `:deep(...)`。

---

## 六、错误拦截走 ekit

采用 EKIT 请求模块时，401 / 422 / 业务错误由已配置的请求插件集中处理。页面或 store 可按实际版本的类型守卫处理业务分支。

---

## 七、违规检测清单（基础库相关）

编写或审查采用 Admin Kit、EUI 或 EKIT 的代码时，按项目启用的包检查以下规则：

| 检查项 | 违规模式 | 严重程度 |
|--------|---------|---------|
| 未查 skill | 使用 Admin Kit、EUI 或 EKIT API 前未先查 `dwy-vue-appkit` skill | 高 |
| Admin Kit 未复用 | 在采用 DWY 管理后台方案或已接入 Admin Kit 的项目中重复实现已有通用能力 | 高 |
| ekit 重复造轮子 | 自造 HTTP / storage / cookie / date / 校验 / 脱敏 等 ekit 已提供能力 | 高 |
| eui 重复造轮子 | 自造已有 UI 组件（Button / Input / Dialog 等） | 高 |
| 组件直调 axios | 组件内 `axios.get` / `fetch` / `new XMLHttpRequest` | **致命 → STOP** |
| 直接 localStorage | `localStorage.getItem` / `setItem` 出现在业务代码 | 高 |
| 直接 new Date | `new Date()` / `toLocaleString` / 直接 `import dayjs` | 高 |
| 旧 axios 例子 | 业务里出现 `axios.create()` / `interceptors.request.use(...)` | **致命 → STOP** |
