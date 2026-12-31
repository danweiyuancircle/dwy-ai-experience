# 工具入口

从 `@dwydev/eui/kit` 具名导入，不引入主题或注册 UI 组件。首选复用宿主已配置的 HTTP 实例。

按[版本与源码定位](../version-resolution.md)确认 EUI。查安装包内的 `dist/kit/module-manifest.json` 定位导出，再查 `dist/kit/index.d.ts` 与模块声明。对应源码在 `foundations/web/eui/src/kit`。清单仅供检索，签名以实际声明为准。

## 防腐层硬性约束（写代码前必读）

这是 ekit **设计核心**，与版本无关。即使读了 .d.ts，也要遵守以下原则：

### 对外类型不允许出现底层库类名

```ts
// 错误：ekit 不导出底层类型
import type { AxiosInstance, IStringifyOptions, CookieAttributes } from '@dwydev/eui/kit'
import { dayjs } from '@dwydev/eui/kit'

// 正确：用 ekit 自有契约
import type { HttpClient, StringifyOptions, CookieOptions } from '@dwydev/eui/kit'
import { now, formatTimestamp } from '@dwydev/eui/kit'
```

### 业务代码禁止直接调底层 API

| 禁止 | 改用 |
|------|------|
| `new Date()` / `toLocaleString()` | `now()` / `formatTimestamp()` / `formatDateTime()` |
| `localStorage.setItem(...)` | `storage.set()` 或 `useStorage()` |
| `navigator.clipboard.writeText(...)` | `copyText()` 或 `useClipboard()` |
| `document.cookie = ...` | `cookie.set()` 或 `useCookie()` |
| `document.addEventListener('click', ...)` | `useEventListener()` |
| 手写 axios 实例 | `createRequest()` |
| 自写 debounce / throttle / clickOutside | `useDebounce()` / `useThrottle()` / `useClickOutside()` |

理由：替换底层实现（如 axios → fetch、dayjs → date-fns）时业务代码不用改，且统一封装能保证 SSR-safe / 跨标签页同步 / 边界处理等开源库已经做好的事。

---

## 重要约束与已知陷阱

源码读不出来的"踩坑经验"，每次写 ekit 代码都遵守：

### request（HTTP 客户端）

- **dwyeapi 响应契约**：用 `unwrapPlugin()` 自动解包 `{ code, message, data, timestamp }`，业务失败自动 reject。`HttpResponse<T>.data` 才是纯业务数据
- **分页**：返回类型用 `PageData<T>`（字段：`items / total / page / page_size`）
- **token 刷新**：`refreshTokenPlugin` 的 `retry: (cfg) => http.request(cfg)` **必填**，否则刷新成功后无法重放失败请求
- **业务错误捕获**：用 `isApiBusinessError(err)` 类型守卫 + `err.ecode` 判断；表单字段错误用 `extractValidationErrors(err)` 剥离 `body./query./path.` 前缀后直接 `form.setErrors()`

### date

- ekit **不暴露** `dayjs` 实例和类型，所有日期运算走函数（`now / formatTimestamp / formatInTimezone / formatDate / formatDateTime / formatTime / formatRelativeTime / formatBy`）
- 入参 `DateInput = string | number | Date`，返回原生 `string / number / Date`

### validators

- 双层 API：布尔函数（`isPhone / isEmail / ...`）用于简单校验；**zod schemas**（`phoneSchema / emailSchema / ...`）用于 vee-validate 集成（配合 `toTypedSchema()`）
- `minLengthSchema(n)` / `maxLengthSchema(n)` 是**工厂函数**，调用后才返回 schema

### hooks

- `useFormPersist(key, initialValue, options?)` 表单刷新自动回填，**默认排除 19 项敏感字段**（password / token / code / otp 等）。需要追加：`options.exclude`；需要完全自定义：`options.disableDefaultExclude: true`
- VueUse 再导出：`useCountdown / useThrottle / useWindowSize / useMediaQuery / useIntersectionObserver / useResizeObserver`（直接用 VueUse 名字，不要找 ekit 自己实现的版本 — 已经废弃）
- `useDebounce` 返回 `Readonly<Ref<T>>`（不是可写 ref，过去版本是可写的，迁移时注意）

### masking

- 纯函数，无依赖
- **输入不符合格式时原样返回，不抛异常**（设计意图：不影响显示流程）

### storage / cookie

- `useStorage()` 是 VueUse 再导出，跨标签页同步 + SSR-safe + 自动 JSON 序列化
- `useCookie(key, default)` 返回 ref：`ref.value = undefined` 自动删除 cookie
- `storage.set()` / `cookie.set()` 自动 JSON.stringify，`get()` 自动 parse

### file

- `downloadFile(url, options?)` 默认 GET，自动从 Content-Disposition 解析文件名
- `requester` 选项接受任何符合 `FileRequester` 契约的对象（axios 实例天然满足）

---

## 模块用途索引

按模块导航。**只提供模块名 + 用途 + 关键导出**，精确签名一律按 [查 API 标准动作](#查-api-标准动作核心每次写-ekit-代码前都做) 读 `.d.ts`。

### request — HTTP 客户端 + dwyeapi 契约

| 类别 | 关键导出 |
|------|---------|
| 工厂 | `createRequest` |
| 内置插件 | `tokenPlugin / headerPlugin / unwrapPlugin / refreshTokenPlugin` |
| 业务常量/守卫 | `SUCCESS_CODE / isApiBusinessError / extractValidationErrors` |
| 核心类型 | `HttpClient / HttpConfig / HttpResponse<T> / HttpError / HttpPlugin / HttpMethod / HttpResponseType / CreateRequestOptions` |
| dwyeapi 契约类型 | `ApiResponse<T> / PageData<T> / ValidationFieldError / ValidationErrorData / CommonBusinessCode / BusinessCode / ApiBusinessError` |

`CommonBusinessCode` 各业务码的 HTTP 状态 + 语义 + 典型处理已写进 `request/api.d.ts` 的 JSDoc，需要时读 .d.ts。

### storage — localStorage 封装

`useStorage` (VueUse 再导出) + `storage` 静态对象（`get / set / remove / clear`）。

### cookie — Cookie 读写

`useCookie` + `cookie` 静态对象（`get / set / remove`）+ `CookieOptions` 类型。

### date — 日期/时间/时区

`now / formatTimestamp / formatInTimezone / formatRelativeTime / formatDate / formatDateTime / formatTime / formatBy`。

### validators — 表单校验

- 布尔：`isPhone / isEmail / isIdCard / isUrl / isRequired / minLength / maxLength`
- zod schemas：`phoneSchema / emailSchema / idCardSchema / urlSchema / requiredSchema / minLengthSchema / maxLengthSchema`

### copy — 剪贴板

`copyText` 快捷函数 + `useClipboard` composable（VueUse 再导出）。

- EUI 6.0.2 起，`copyText` 在没有 Clipboard API 时（如内网 HTTP 页面）自动改用 `execCommand('copy')`，弹窗内同样可用。在点击等用户操作的处理函数中直接调用，业务侧不再预判 `navigator.clipboard` 或另写兼容实现。浏览器拒绝写入时抛出 `DOMException`，由调用方提示用户手动复制。EAdminAiKeyCard 和 EApiKeyPage 的复制按钮自动生效。
- EUI 6.0.1 及更早版本的 `copyText` 只使用 Clipboard API，在非本机 HTTP 页面会失败。
- `useClipboard` 默认不启用 `execCommand`，在非本机 HTTP 页面不执行复制。传 `{ legacy: true }` 后可用，但不报告复制失败，弹窗内可能未实际写入。HTTP 页面、弹窗内或要求确认写入结果时，组件内也用 `copyText`。

### qs — 查询字符串

`stringify / parse` + `StringifyOptions / ParseOptions`。

### file — 文件下载

`downloadFile / saveBlob / formatFileSize` + `DownloadOptions / FileRequester`。

### hooks — Vue Composables

- ekit 自有：`useFormPersist / DEFAULT_SENSITIVE_FIELDS / UseFormPersistOptions / UseFormPersistReturn / useDebounce / useClickOutside / useEventListener`
- VueUse 再导出：`useCountdown / useThrottle / useWindowSize / useMediaQuery / useIntersectionObserver / useResizeObserver`

### masking — PII 脱敏

`maskPhone / maskEmail / maskIdCard / maskBankCard / maskName / maskAddress / maskIp / maskLicensePlate / maskText`。

每个函数的脱敏规则 + `@example` 已写进 `masking/index.d.ts` 的 JSDoc（如 `maskPhone('13812345678') → '138****5678'`），需要时读 .d.ts。
