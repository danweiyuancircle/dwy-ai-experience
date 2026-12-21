# dwyeapi 核心

0.19.1 起，业务和测试统一使用 `dwyeapi.security.create_token` 与 `decode_token`，不直接导入 JWT 实现。签发时传 expires_minutes 或声明中的整数 exp，可用 key_id 指定密钥标识。验签时传预期 audience、issuer 及 required_claims，失败返回 None。登录会话仍须通过会话后端校验撤销状态和用户绑定。

0.19 起要求 FastAPI >=0.136.1,<1 和 Starlette >=1.7.0。更新宿主锁文件并重建镜像。微信支付回调路径不得与子路由重复。认证使用 PyJWT，检查业务及测试中的 `from jose`，改用 `import jwt`，验签时显式指定允许的算法和预期受众，核对旧令牌的签发时间与密钥要求。

0.18.1 起，固定窗口计数用 `dwyeapi.cache.incr_with_ttl(redis, key, ttl_seconds=...)`，需 Redis 7 及以上。滑动过期不能使用该接口。自定义 API Key 鉴权通过 `dwyeapi.apikey.signing.nonce_window_seconds` 计算完整双向验签窗口。

按[版本与源码定位](../version-resolution.md)核实应用解释器和统一发行版本。宿主显式装配配置、日志、数据库、Redis、异常处理和资源关闭。用 `register_exception_handlers` 统一处理异常，响应与分页沿用公开模型。

- 系统配置、公告和密钥分别从 `dwyeapi.system_config`、`dwyeapi.announcements`、`dwyeapi.apikey` 选择使用。配置按应用构造，避免把请求用户、连接、权限对象或密钥暴露在管理接口。
- 对象存储和下载使用 `dwyeapi[storage]`，查 `dwyeapi.storage`、`dwyeapi.downloads`。宿主注入授权、配额、仓储和日志，负责记录表迁移。验证签名过期、按实际响应字节结算、日志重放去重和重复请求。
- 后台任务按需选择 `dwyeapi[tasks]`。发信与邮件事件接收分开装配。

| 资料 | 何时读 |
| --- | --- |
| [分层](shared/layering.md) | EAPI 与业务服务边界 |
| [时区](shared/timezone.md) | 时间处理 |
| [响应信封](shared/response-envelope.md) | HTTP 响应与错误 |
| [防腐层](shared/anticorruption.md) | 已采用 EAPI 的基础能力约束 |
| [邮件与邮箱](mail.md) | Provider、验证码与地址规范化 |
| [任务接入](tasks-integration-guide.md) | 使用 tasks extra |

## 源码与接入

先读实际环境的公开接口、实现、测试和项目已有调用。资料不足时再查同一安装来源的源码：发布包可查 `dwyeapi@<实际版本>` tag 的 `foundations/backend-py/src/dwyeapi/`，Git 依赖查锁定提交。默认分支不能替代；tag 缺失也不影响读取已安装源码。

核对配置环境、数据库/缓存/任务资源的生命周期、异常与响应装配、可选 extra 和失败路径；产品模型与业务状态留在宿主。只读 docstring 不足以证明行为时，继续查实现和相关测试。缺少确切依据时说明未确认项，不猜 API，也不为匹配资料自动升级。
