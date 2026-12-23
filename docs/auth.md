# 认证模块

认证按调用端和会话类型拆分，应用数据库与商品/业务规则由宿主维护。

认证包按平台归入 `foundations/backend-py/`、`foundations/web/`、`foundations/apple/`；本文件保留跨端入口总览，包名、公开 API 和宿主装配方式不随目录调整改变。

| 位置 | 产品 / 包 | 用途 |
| --- | --- | --- |
| `foundations/apple/packages/Shared/eshared-kit/Auth` | SwiftPM `ESharedKit` | 邮箱密码与 Google 用户会话、HTTP 协议、刷新凭据 Keychain 存储；iOS/macOS 共用 |
| `foundations/apple/packages/iOS/ekit/UI/Auth` | SwiftPM `EIosKit` | 邮箱密码登录、验证码注册自动登录、密码重置；自带中英文 SwiftUI 页面 |
| `foundations/apple/packages/iOS/ekit/Core`、`foundations/apple/packages/macOS/ekit/Core` | `EIosKit`、`EMacKit` | Google 登录呈现，共用 `ESharedKit` 的认证逻辑 |
| `foundations/backend-py/packages/eauth` | Python `dwyeapi[auth]` / `dwyeapi.auth` | 基于 EAPI 的邮箱密码/Google 用户认证、可选滚动续期与独立管理员 Cookie 认证 |
| `foundations/web/eui/src/auth` | npm `@dwydev/eui/auth` | 现有管理员登录组件、会话与同源 Cookie API |

用户 token 与管理员 Cookie 不互相接受。邮箱验证码由应用数据库原子核销、eapi 邮件通道发送；本轮未增加 Apple 登录或 Google Web 登录。邮件密钥、验证码HMAC密钥、会话策略与 Google OAuth client ID 等运行配置由各宿主注入，不能放入可复用默认配置。

所有 iOS/macOS 代码统一在 `foundations/apple/`，从仓库根 `Package.swift` 选择同名 product；邮箱组件见 `foundations/apple/Docs/EMAIL_PASSWORD_AUTH.md`，Google 接入见 `foundations/apple/Docs/GOOGLE_AUTH.md`。Node/Python 包公开发布，Apple 通过同一公开 Git 仓库的语义化标签使用 SwiftPM；分发与安装见 `docs/private-distribution.md`，各端的配置接口见对应模块文档。
