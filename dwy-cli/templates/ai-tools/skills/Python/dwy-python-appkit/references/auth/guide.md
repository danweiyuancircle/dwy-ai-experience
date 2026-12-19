# 认证与会话

0.19.1 起，共享 Google Web 受众时使用 `EOfficialGoogleVerifier(config, allowed_client_ids=原生客户端元组)`，在官方验签成功后检查 azp。共享模式必须传对应应用的白名单。空元组拒绝全部来源，省略参数保留独立受众模式。宿主不再二次解码令牌。

选择 `dwyeapi[auth]`，从 `dwyeapi.auth` 按宿主的用户表与会话策略装配。

- 已有用户模型的应用使用 EAuthRuntime、SessionBackend 和 install_runtime_auth。用 build_runtime_tables 核对所需表，迁移由宿主执行。需要库管理认证表时核对 EAuthService、build_auth_tables 与 install_auth_routes。
- 使用 SQLAlchemy 刷新会话表时查 `dwyeapi.auth.refresh` 的 ERefreshSessions 和 RefreshPolicy，注入有效用户查询、表与时钟。验证并发刷新、撤销、过期和退出。
- PasswordPolicy 校验新密码强度，已有密码使用 matches_existing。AuthLimits、EmailAuthConfig、SessionPolicy 分别控制限流、邮箱验证和会话。邮件设置见[发信](../eapi/mail.md)。
- 第三方身份接入核对提供方、受众、签名、绑定关系和用户准入。绑定或移除登录方式前验证当前身份，保留可用登录途径。身份契约见 `dwyeapi.identity`。
- 管理端通过 `dwyeapi.auth.admin` 的 AdminAuthConfig 和 install_admin_auth 单独装配。管理员 Cookie 与用户凭据隔离，检查登录、恢复、退出和越权失败。不要把凭据、验证码或令牌写入日志和能力响应。
