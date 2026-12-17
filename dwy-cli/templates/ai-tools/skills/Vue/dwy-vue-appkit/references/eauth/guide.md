# 认证模块

- 管理员登录从 `@dwydev/eui/auth` 引入 EAdminLogin、createAdminAuthApi 和 createAdminSession。每个应用独立创建会话，使用同源 Cookie。恢复、登录、退出和 401 失效都要验证，服务端负责权限判断。
- 账户页面从 `@dwydev/eui/auth/account` 按路由加载。EAuthCapabilities 从服务端读取密码策略与验证码冷却时间。宿主提供协议、验证码、路由和会话写入。
- 密钥管理从 `@dwydev/eui/auth/api-key` 按授权加载。禁止将密钥写入日志或公开配置。
