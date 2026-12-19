# dwyeapi

Lightweight FastAPI infrastructure package for shared use across projects.

[Unified package, Extras and migration guide](docs/unified.md) · Python 3.11+

## Install

From 0.19.1, use `dwyeapi.security.create_token` and `decode_token` for application JWTs. Set the expected `audience`, `issuer` and `required_claims` when verifying tokens. Application sessions must still use the session backend to enforce revocation. For a shared Google Web audience, pass a tuple of native client IDs to `EOfficialGoogleVerifier(config, allowed_client_ids=...)`.

Version 0.19 requires FastAPI >=0.136.1,<1 and Starlette >=1.7.0. Refresh the consumer lockfile and rebuild deployment images. JWT helpers now use PyJWT. Replace direct imports of python-jose in applications and tests, and check existing token timestamps, audiences and signing algorithms.

Version 0.18 requires Redis 7 or later for fixed-window counters. Email verification uses multi-key transactions on a single Redis instance. Cross-slot Redis Cluster transactions are unsupported. Custom email providers must accept the optional `max_attempts` argument when enforcing per-code limits.

For WeChat Native queries, handle `dwyeapi.payment.protocols.UnpaidQuery` before reading settlement fields. Only a verified successful payment with the expected order and amount can be credited.

```bash
pip install dwyeapi
```

## Modules

- [Metered downloads](docs/downloads.md) — scoped, expiring links and idempotent access-log reconciliation.

- `config` — BaseSettings with required fields (database_url, redis_url, secret_key) + runtime environment API (`is_dev()` / `is_prod()` / `get_environment()`)
- `exceptions` — AppError hierarchy + FastAPI exception handlers
- `database` — Async SQLAlchemy engine/session factory + Base + TimestampMixin
- `dependencies` — `get_db()` FastAPI dependency
- `security` — JWT create/verify + bcrypt hash/verify (stateless)
- `cache` — Async Redis connection manager
- `response` — Unified API response helpers
- `pagination` — PaginationParams + paginate helper
- `logger` — Facade logger (loguru-backed) with daily + size rotation and stdlib interception; downstream code depends on `dwyeapi.logger.ELogger`, not loguru directly
- `email` — 邮箱规范化（Gmail plus / 点号 / googlemail 折成同一收件箱）+ 常见个人域名白名单（`is_common_email_domain` / `require_common_email_domain`，注册查重必须走 `canonicalize_email`）
- `device` — 可选 `[device]` 门面，复用 Python 3.9+ 的零运行时依赖设备指纹核心；[安装、契约与原生测试](packages/edevice-fingerprint/README.md)。仅私有 Release 分发，根导入不强制安装。
- `providers.email` — 邮件验证码 Provider 工厂(内置 resend;支持业务通过 `register_email_provider` 注入自定义实现；验证码 Redis key 已自动规范化)
- `dwyeapi.notify` — install `dwyeapi[notify]`, `dwyeapi[apple]`, `dwyeapi[email-notify]` or `dwyeapi[wechatpay]` for each source.

## Environment (dev / prod)

`BaseSettings` 暴露顶层 `environment` 字段,可选值 `"dev" | "prod"`,**默认 `"prod"`**(保守派,误配置时也按 prod 行为)。eapi **不再提供 `debug` 字段** —— 所有"调试开关"统一判断 `is_dev()`,避免两个维度互相冲突。

```bash
# .env
ENVIRONMENT=dev          # 开发环境;留空或 prod 即生产
```

业务代码通过 `dwyeapi.is_dev()` / `dwyeapi.is_prod()` / `dwyeapi.get_environment()` 读当前环境。

### FastAPI docs/redoc/openapi 仅 dev 暴露

非 dev 环境必须关闭 Swagger/ReDoc/OpenAPI schema 三个端点,避免线上暴露路由和字段元信息:

```python
from dwyeapi import is_dev
from fastapi import FastAPI
from app.config import Settings

settings = Settings()  # 实例化会把 environment 同步到 dwyeapi 全局

app = FastAPI(
    title="My API",
    docs_url="/docs" if is_dev() else None,
    redoc_url="/redoc" if is_dev() else None,
    openapi_url="/openapi.json" if is_dev() else None,
)

# SQL echo、慢路由 profiling、中间件堆栈打印等调试性质开关也统一用 is_dev() 守护
engine = create_async_engine_factory(settings.database_url, echo=is_dev())
```

## 按需注册的应用模块

参阅 [应用装配指南](docs/application-modules.md)。运行期配置、公告管理与 SDK 鉴权可独立注册。需要 S3 操作时安装 dwyeapi[storage]。认证安装 dwyeapi[auth]，公开的验证码冷却时间和密码规则由当前应用的 Pydantic 模型生成。

