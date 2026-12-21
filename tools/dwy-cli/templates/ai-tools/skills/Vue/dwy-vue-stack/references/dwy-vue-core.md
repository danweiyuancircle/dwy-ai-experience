---
description: DWY 团队 Vue 3 + TypeScript + Vite + Tailwind CSS 4 应用层规范
paths:
  - "**/*.vue"
  - "**/*.ts"
  - "**/vite.config.*"
---

# DWY 团队 Vue 应用层开发规范

适用于明确采用相应团队规范的 Vue 3 + TypeScript + Vite + Tailwind CSS 4 项目，按已确认的采用范围使用各章节。

---

## 一、项目结构与业务聚合（强制）

采用团队 Monorepo 四层架构时，通过 `dwy-vue-architecture` 查分层与依赖约定。本节约定功能域内的文件名。

- 一个功能目录内文件名固定：`api.ts` / `store.ts` / `types.ts` / `route.ts`（单数、不带功能前缀）
- 单文件超过约 400 行时再考虑拆分，**禁止**未到规模就预拆分
- 测试目录与源码并列、镜像业务聚合（采用团队 Vitest 约定时，详见 [测试](dwy-vue-testing.md)）

## 二、组件规范

### 强制使用 Composition API + `<script setup>`

```vue
<!-- 正例 -->
<script setup lang="ts">
import { ref, computed } from 'vue'

const count = ref(0)
const doubled = computed(() => count.value * 2)
</script>

<!-- 反例：禁止 Options API -->
<script lang="ts">
export default {
  data() { return { count: 0 } },
}
</script>
```

### 组件文件块顺序

```vue
<script setup lang="ts">
// 1. 类型导入
import type { UserInfo } from '@/features/users/types'

// 2. 组件 / 工具导入
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'

// 3. Props / Emits
const props = defineProps<{ userId: number; title?: string }>()
const emit = defineEmits<{ submit: [data: UserInfo]; cancel: [] }>()

// 4. Store / Router
const router = useRouter()

// 5. 响应式状态
const loading = ref(false)

// 6. 计算属性
const isValid = computed(() => !!props.title)

// 7. 方法
async function handleSubmit() { /* ... */ }

// 8. 生命周期
onMounted(() => { /* ... */ })
</script>

<template>
  <!-- 模板 -->
</template>
```

### 命名规范

| 类型 | 风格 | 示例 |
|------|------|------|
| 组件文件 | `PascalCase.vue`，接入 EUI 时必须加 E 前缀 | `EUserProfile.vue` |
| 页面组件 | `PascalCase` + View 后缀，接入 EUI 时必须加 E 前缀 | `EDashboardView.vue` |
| 组合式函数 | `use` + PascalCase | `useDictionary.ts` |
| Store 文件 | `camelCase.ts` | `auth.ts`、`menu.ts` |
| 类型文件 | `camelCase.ts` | `user.ts` |
| 工具文件 | `camelCase.ts` | `format.ts` |
| 变量 / 函数 | `camelCase` | `userName` / `handleSubmit` |
| 类型 / 接口 | `PascalCase` | `UserInfo` |
| 常量 | `UPPER_SNAKE_CASE` | `MAX_PAGE_SIZE` |
| 事件处理函数 | `handle` + 动作 | `handleLogin` |
| 布尔变量 | `is/has/can/should` 前缀 | `isLoading` / `hasPermission` |

### 魔法字符串提取常量

同一字符串字面量在文件内出现 ≥ 2 次时，**必须**提取为常量。跨文件复用的 key 放 `shared/constants/`。

### 禁止的写法

- 单字母变量（循环索引除外）
- 不带语义的布尔变量（`const active = ref(true)` → `const isActive = ref(true)`）
- 模板中复杂表达式（提取为 `computed`）

---

## 三、TypeScript 规范

### 强制规则

- 所有 `.ts` / `.vue` 必须用 TypeScript
- **禁止** `any`，除非与外部动态库交互且无法确定类型；使用时必须附中文注释说明原因
- 类型导入用 `import type`
- 联合类型代替 `enum`：`type Status = 'active' | 'inactive'`
- 现代语法：`string[]` 而非 `Array<string>`

### 类型标注

```typescript
// Props 泛型
const props = defineProps<{ title: string; items: UserInfo[] }>()

// Emits 泛型
const emit = defineEmits<{ change: [value: string] }>()

// ref 泛型（复杂类型）
const user = ref<UserInfo | null>(null)
const list = ref<UserInfo[]>([])

// 反例
const user = ref(null)         // 类型推为 Ref<null>
const list = ref([])           // 类型推为 Ref<never[]>
```

### 类型组织

- 跨业务共享类型放 `shared/types/`
- 业务内部类型放该业务的 `types.ts`
- 组件内部一次性类型直接在 `<script setup>` 中声明

---

## 四、路由规范

### 强制规则

- 路由组件**必须** `() => import()` 懒加载
- 认证守卫在 `router.beforeEach`，**禁止**在组件中检查
- meta 字段必须通过 `RouteMeta` 类型扩展声明
- 路径用 **kebab-case**：`/user-profile`，**禁止** `camelCase`

```typescript
// core/router.ts
import { createRouter, createWebHistory } from 'vue-router'

const router = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/dashboard',
      name: 'Dashboard',
      component: () => import('@/features/dashboard/views/EDashboardView.vue'),
      meta: { requiresAuth: true },
    },
  ],
})

router.beforeEach((to) => {
  const authStore = useAuthStore()
  if (to.meta.requiresAuth && !authStore.isLoggedIn) {
    return { name: 'Login' }
  }
})
```

```typescript
// shared/types/router.d.ts
import 'vue-router'

declare module 'vue-router' {
  interface RouteMeta {
    requiresAuth?: boolean
    requiresAdmin?: boolean
    title?: string
  }
}
```

---

## 五、组合式函数（Composables）

- 文件名与函数名以 `use` 开头
- 返回**对象**（非数组），便于解构与按需取

```typescript
export function useList<T>(fetchFn: () => Promise<T[]>) {
  const items = ref<T[]>([])
  const loading = ref(false)
  async function refresh() {
    loading.value = true
    try { items.value = await fetchFn() } finally { loading.value = false }
  }
  onMounted(refresh)
  return { items, loading, refresh }
}
```

通用 hooks（debounce / throttle / clickOutside / mediaQuery 等）**禁止**自己造，优先复用成熟现成方案。

---

## 六、API 请求规范

### 强制规则

- HTTP 客户端全局唯一实例放 `core/http.ts`，业务代码从该实例导入，**禁止**每个模块各自创建客户端
- 每个业务模块的 API 函数集中在该业务目录的 `api.ts`，按业务域隔离
- 每个 API 函数**独立导出**，**禁止** `default export`
- 请求参数 / 响应**必须**类型标注

### 示例

```typescript
// features/users/api.ts —— 该业务的 API
import { request } from '@/core/http'
import type { UserInfo, UserCreate } from './types'

export function getUsers(params: { page: number; page_size: number }) {
  return request.get<{ items: UserInfo[]; total: number }>('/users', { params })
}

export function createUser(data: UserCreate) {
  return request.post<UserInfo>('/users', data)
}
```

### 错误处理契约

- 401 / 422 / 业务错误的统一处理放在 HTTP 客户端拦截层，不散落到每个调用点
- **禁止**每个 API 调用都包 `try/catch`，只在页面级或 store 级统一处理

---

## 七、模板规范

以下原生标签示例仅用于未接入 EUI 的目标。接入 EUI 时按 `dwy-vue-appkit` 使用 E 组件，包含列表布局、文字和业务组件。

```vue
<!-- v-if / v-for 不在同元素，v-for 必须带 :key -->
<p v-for="item in activeList" :key="item.id">{{ item.name }}</p>

<!-- 事件：方法引用 / 传参用箭头函数 -->
<button type="button" @click="handleSubmit">提交</button>
<button type="button" @click="() => handleDelete(item.id)">删除</button>

<!-- 组件 PascalCase -->
<UserCard :user="user" @select="handleSelect" />

<!-- 双向绑定优先 v-model -->
<label>姓名 <input v-model="form.name"></label>
```

**禁止**：
- `v-if` 与 `v-for` 同元素
- 模板中复杂表达式 / 内联多语句
- `kebab-case` 组件名 / 模板中写 `.value`

### 用户输入限长

业务页里接收用户输入的控件（`input` / `textarea` / 富文本 / 文件 / 批量项）要有长度或大小上限，并用该页的 schema 再校验一次，防止粘贴绕过 `maxlength`。

上限按字段语义定：用户名几十字符、描述几百、正文几千、图片几 MB。组件库的 Input 只提供 `maxlength` 这类 prop，不在组件内部写死业务上限。

后端校验按实际后端框架处理。只改组件库、没有业务表单时，不要给每个控件塞一套 schema。

---

## 八、样式规范

### 强制使用 Tailwind CSS 4

```vue
<!-- 正例 -->
<section class="flex p-6" aria-label="账户信息"></section>

<!-- 反例 -->
<div style="display: flex; padding: 24px;">
```

### 允许 scoped CSS 的场景

- 第三方组件库内部样式覆盖（`:deep(...)`）
- 复杂动画定义
- 无法用 Tailwind 表达的样式

### 响应式与暗色

```vue
<!-- mobile-first -->
<section class="w-full md:max-w-lg" aria-label="账户信息"></section>

<!-- 语义色随主题切换 -->
<p class="text-gray-600 dark:text-gray-300">最近更新时间</p>
```

---

## 九、Vite 配置

```typescript
// vite.config.ts
import { fileURLToPath, URL } from 'node:url'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import tailwindcss from '@tailwindcss/vite'

export default defineConfig({
  plugins: [vue(), tailwindcss()],
  resolve: {
    alias: { '@': fileURLToPath(new URL('./src', import.meta.url)) },
  },
  server: {
    port: 5173,
    proxy: {
      '/api': { target: 'http://127.0.0.1:8000', changeOrigin: true },
    },
  },
})
```

| 规则 | 说明 |
|------|------|
| 路径别名 | 必须配 `@` → `src/` |
| API 代理 | 开发环境必须配 `/api` 代理到后端 |
| 端口 | 默认 5173，可在 `.env` 覆盖 |

---

## 十、错误处理

```typescript
// 异步操作必须有 try / catch 与 loading
async function handleSubmit() {
  loading.value = true
  try {
    await createUser(formData.value)
    message.success('创建成功')
  } catch {
    message.error('创建失败')
  } finally {
    loading.value = false
  }
}
```

- 401 / 422 / 业务错误的拦截放在 HTTP 客户端拦截层统一处理，**禁止**每个 API 都包 try-catch
- **禁止**空 catch（`try { ... } catch {}` 吞异常）
- 异步操作**必须**有 loading 状态

---

## 十一、环境变量

```bash
# .env.development
VITE_API_BASE_URL=http://localhost:8000/api

# .env.production
VITE_API_BASE_URL=/api
```

| 规则 | 说明 |
|------|------|
| `.env.example` | 必须存在，列出所有变量名 + 注释 |
| `.env` | **禁止**提交 git |
| 命名 | 前端变量必须 `VITE_` 前缀才暴露给客户端 |
| 硬编码 | **禁止**硬编码 API 地址 / 密钥 |

---

## 十二、导入规范

### 顺序（组间空行）

```typescript
// 1. Vue / vue-router 核心
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'

// 2. 第三方 / 内部包
import { storeToRefs } from 'pinia'

// 3. 项目内（@ 别名）
import { useAuthStore } from '@/features/users/store'
import type { UserInfo } from '@/features/users/types'
```

### 强制规则

- **必须**用 `@` 别名，**禁止**超过 2 层的相对路径回溯
- 类型用 `import type`，**禁止**与值混合导入

---

## 十三、注释规范

### 强制规则

1. 文件顶部**必须**有中文概述注释，说明文件职责
2. 所有**导出**的方法 / 函数 / 类 / 接口 / 类型**必须**有中文注释
3. 接口字段**必须**逐个 `/** */` 注释
4. 注释说明 **why**（动机 / 边界 / 约束），不复述代码做了什么
5. 全部使用**中文**，**禁止**混用中英文
6. 代码改了，注释**必须**同步更新

### 临时代码

业务待办注明责任人和完成条件。正式代码与测试代码都不得提交临时假数据、假成功或跳过校验的调试分支。提交前核对实际调用与断言，移除临时实现及其标记。

### 示例

```typescript
/**
 * 用户基础信息
 */
export interface UserInfo {
  /** 用户 UUID（对外标识，禁止暴露内部自增 id） */
  uuid: string
  /** 用户名（登录账号） */
  username: string
  /** 角色：admin=管理员，user=普通用户 */
  role: 'admin' | 'user'
}

/**
 * 格式化金额显示（输入单位为分，输出元）
 * @param value 金额数值，单位：分
 * @param currency 货币符号，默认 ¥
 */
export function formatMoney(value: number, currency = '¥'): string {
  return `${currency}${(value / 100).toLocaleString()}`
}
```

### 可省略

- 一目了然的 getter / setter
- 测试 `describe` / `it` 块（用例名即描述）
- 组件内部 < 5 行的简单辅助函数

---

## 十四、违规检测清单

AI 编写或审查 Vue 代码时，**必须**检查以下违规模式：

| 严重程度 | 动作 |
|---------|------|
| **致命** | **立即 STOP**，必须修正后才能继续 |
| **高** | 必须修正后才能继续，向用户说明 |
| **中** | 提示风险，建议修正 |

| 检查项 | 违规模式 | 严重程度 |
|--------|---------|---------|
| 技术层散落 | 顶级 `views/` / `components/` / `stores/` / `api/` 把不同业务混放 | 高 |
| Options API | `<script>` 中 `export default { data, methods, ... }` | **致命 → STOP** |
| Options Store | 采用团队 Pinia 约定时使用 `defineStore(id, { state, actions })` | **致命 → STOP** |
| any 无注释 | 使用 `any` 但未注释说明原因 | 高 |
| `v-if` + `v-for` 同元素 | 同一元素既 `v-if` 又 `v-for` | 高 |
| 模板复杂表达式 | 模板中 `.filter(...).length > 0` 等多语句 | 中 |
| 解构 store 丢响应性 | Pinia 中用 `const { x } = store` 读取响应式状态（应用 `storeToRefs`） | 高 |
| 注释缺失 | 导出函数 / 类型 / 接口字段无中文注释 | 中 |
| 注释为英文 | 项目中文环境下写英文注释 | 中 |
| 临时假实现或调试旁路 | 正式或测试代码含临时假数据、假成功或跳过校验的分支 | 高 |
| 硬编码 API 地址 | URL 直接写在代码里，未走 `import.meta.env` | 高 |
| 相对路径回溯 | `../../../` 跨层导入 | 中 |
| scoped 替代 Tailwind | 大段 scoped CSS 实现可用 Tailwind 表达的样式 | 中 |
| 测试与源码混放 | 采用团队 Vitest 约定时，测试文件放 `src/` 内（详见 [测试](dwy-vue-testing.md)） | 高 |
