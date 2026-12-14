# @dwydev/eauth

## 0.4.0 - 2026-12-14

- 支持 EUI 3。

- 破坏性变更：使用方需将共享依赖升级到 Vue ^3.5.47，再更新本包。

## 0.3.0 - 2026-12-13

- 破坏性变更：前端管理员认证库更名为 EAuth。把依赖与导入从 `@dwydev/auth-web` 改为 `@dwydev/eauth`，登录组件及 Cookie 会话接口不变。
- Playground 文档入口改为 `#/eauth`，后端认证包保持独立。

## 0.2.0 - 2026-12-06

- 登录组件和 Props 改名为 EAdminLogin 和 EAdminLoginProps。

## 0.1.0 - 2026-11-18

### 首次发布

- 提供 Vue 3 管理员登录组件 `AdminLogin`，支持登录后的站内跳转校验。
- 提供同源 Cookie 认证 API 和响应式内存会话，支持登录、恢复会话、注销及会话失效处理。
