# @dwydev/eauth

当前源码需要 Vue ^3.5.47。升级时请同步更新应用依赖和锁文件。

EAuth 0.3.0 起使用新包名。将依赖和导入路径中的 `@dwydev/auth-web` 替换为 `@dwydev/eauth`。

根入口提供管理员登录、同源 Cookie API 与内存会话。账户和密钥模块按需导入。根入口不加载用户站的路由和数据接口。

## 用户账户

从 @dwydev/eauth/account 导入 EAuthCapabilities，给 loadCapabilities 传入返回能力接口 data 的异步函数。用默认插槽的 v-slot="policy" 和表单上的 v-bind="policy" 传入 passwordPolicy 与 cooldownSeconds。它只适用于已启用邮箱验证码的表单，按组件实例读取，不在应用间共享缓存。加载错误或响应不合规时不挂载表单，用户可以重试。已有账号登录直接使用 EAccountLogin，不依赖此请求。

从 @dwydev/eauth/account 导入 EAccountLogin、ERegisterPage、EPasswordResetPage 和 EAccountSettings。使用 Vue Router、EUI、EKit 和 EAdmin。页面放在 EConfigProvider 内，样式扫描包含本包 dist 下的 JS。

登录和注册使用宿主提供的品牌、路由和 namespace，持久化域须按应用隔离。宿主提供登录、发码、验证、提交与资料更新函数。onAuthenticated 接受会话，由宿主安全保存并决定登录后去向。注册协议以 consent.terms 和 consent.privacy 注入，对话框与版本同时提供。个人中心只读取当前用户。

验证码冷却秒数和 passwordPolicy 分别使用服务端能力接口的 email_resend_after 和 password_policy。校验组件由宿主提供 verify 和 reset。找回密码页采用先验证、再提交重置凭据的两步协议。后端使用单次 challenge 时需由宿主明确适配，不要将未经验证的验证码当作已验证凭据。

## 密钥管理

从 @dwydev/eauth/api-key 导入 EApiKeyPage 与 EAdminAiKeyCard。宿主提供 SdkKeyApi。只有管理员授权后才在 admin 插槽挂载 EAdminAiKeyCard，并传入独立的 AdminKeyApi。普通用户页面不调用管理员接口。凭据只在签发时交付，禁止在诊断日志和浏览器存储里记录原文。

## 管理员登录

源码仓库公开，安装包通过 `.github/workflows/publish-eauth.yml` 发布到公开 npm；发布后可使用 `pnpm add @dwydev/eauth` 安装，无需源码仓库权限。

```ts
import { createAdminAuthApi, createAdminSession } from '@dwydev/eauth'

const session = createAdminSession(createAdminAuthApi({
  baseURL: '/api/admin',
  onSessionExpired: () => session.invalidate(),
}))
await session.restore() // 新页面会话必须由服务器校验 Cookie
```

在宿主 `EConfigProvider` 内使用 `EAdminLogin`，传入 `auth={ login: session.login }`、品牌 `brand`、固定可信的 `homePath`/`loginPath`，以及可选的不可信 `redirect`、`initialError`。监听 `authenticated(identity, path)` 后由宿主路由跳转。`redirect` 只允许站内路径，拒绝协议相对 URL、反斜线、控制字符和歧义的编码分隔符。宿主必须处理导航失败。

`createAdminAuthApi` 只接受同源根地址（例如 `/api/admin`），跨源后端须由宿主反向代理。三个端点为 `POST /auth/login`、`GET /auth/me`、`POST /auth/logout`；成功响应为 `{ code: 'SUCCESS', data }`，身份数据只保留 `username`。POST 登录 body 为 `{ username, password }`。用户名去首尾空格后为 1–64 字符，密码为 1–256 字符；不以客户端校验替代后端校验。HTTP/业务/格式/网络错误均 reject；`AdminAuthError.response.status` 提供 HTTP 状态。

请求使用 `credentials: 'same-origin'`、`mode: 'same-origin'`、`redirect: 'error'`、`cache: 'no-store'` 和 15 秒超时。浏览器管理 HttpOnly Cookie；本包不读写 Cookie、localStorage/sessionStorage 或 Bearer token。需要支持标准 fetch 与 `AbortSignal.timeout` 的浏览器。Cookie 的 Secure/SameSite/CSRF 检查仍由后端负责。

`createAdminSession` 每次调用返回独立实例，`administrator` 为只读 Vue ref；`login`、`restore` 在成功时更新安全身份，失败清空身份；`logout` 在服务端撤销成功后清空，失败保留重试入口。`invalidate` 处理业务 API 的 401，并使此前在途响应失效。身份仅用于显示，所有授权仍由服务端确认。

宿主已有 Vue/EUI/lucide peers，不新增运行时依赖。宿主加载 EUI theme 与 Tailwind，并增加：

```css
@source "../node_modules/@dwydev/eauth/dist/**/*.js";
```

从仓库根运行：

```sh
pnpm --dir frontend/eauth test
pnpm --dir frontend/eauth build
pnpm --dir frontend/eauth pack
node frontend/eauth/scripts/smoke-pack.mjs
```

Node 26 的实验性全局 localStorage 会覆盖 jsdom，可仅在本地单测命令前设置 `NODE_OPTIONS=--no-experimental-webstorage`；CI 使用仓库固定 Node 22.14。测试清单见 `frontend/eauth/tests/TEST_CASES.md`。
