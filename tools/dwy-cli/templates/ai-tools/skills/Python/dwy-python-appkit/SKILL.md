---
name: dwy-python-appkit
description: 使用或排查 DWY 自有 Python 基础包，包括 EAPI、认证、支付、通知和设备指纹时使用。
---

# Python 自有基础包

## dwyeapi 0.16.0 起统一接入

开发和评审时按[基础能力复用清单](references/dwy-python-base-lib.md)检查调用边界。

Python 3.11 及以上只安装一个发行包 `dwyeapi`。核心和所有模块共享一个版本，按需选择 Extras。仅使用核心时直接安装 `dwyeapi`。例如认证和支付项目可执行 `uv add 'dwyeapi[auth,payment]'`，以项目约束和锁文件决定具体版本。不要默认安装 all 或 dev。

先按[版本索引](references/version-resolution.md)确认解释器、锁文件和实际导入路径，匹配统一包版本后再查对应模块。下文通用约定与所选版本有差异时，以该版本指南和实际公开接口为准。Extra 只补依赖，启用路由、连接资源和启动任务由应用显式装配。未启用的模块不能在核心入口提前导入可选 SDK。

**项目接入自有基础包后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 数据库、响应、任务、认证、支付和通知等已有能力禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的模块。

## 按需求读取资料

| 需求 | 安装选择 | 接入资料 |
| --- | --- | --- |
| 对象存储、签名下载和流量对账 | `dwyeapi[storage]` | [EAPI](references/eapi/guide.md) |
| FastAPI 基础设施、响应、数据库、任务 | `dwyeapi` | [EAPI](references/eapi/guide.md) |
| 邮件验证码与投递 | `dwyeapi[email]` | [发信](references/eapi/mail.md) |
| 用户认证、会话、管理端认证 | `dwyeapi[auth]` | [认证](references/auth/guide.md) |
| 支付网关、订单和回调 | `dwyeapi[payment]`，按需加 `alipay`、`migrations` | [支付](references/payment/guide.md) |
| 多目标通知与投递 | `dwyeapi[notify]` | [通知](references/notify/guide.md) |
| Webhook 接收、发送和事件 | `dwyeapi[notify]` 及相应来源 | [Webhook](references/webhooks/guide.md) |
| Apple 服务端事件 | `dwyeapi[apple]` | [Apple 通知](references/apple-notify/guide.md) |
| 邮件事件 | `dwyeapi[email-notify]` | [邮件通知](references/email-notify/guide.md) |
| 微信支付事件 | `dwyeapi[wechatpay]` | [微信支付通知](references/wechatpay-notify/guide.md) |
| 设备指纹 | `dwyeapi[device]` | [设备指纹](references/device-fingerprint/guide.md) |

只读本次任务涉及的资料，不加载全部模块或自动引入依赖。框架适配、可选 extra、配置、存储和生命周期按实际版本核对；产品模型、会话策略、HTTP 装配与权益由宿主按相应契约承担。语言与异步规范使用 `dwy-python`，分层使用 `dwy-python-architecture`，FastAPI 接口开发使用 `dwy-fastapi`。

## 后续迭代

以 dwyeapi 0.16.0 为统一发行起点。新增模块沿用 `foundations/backend-py/pyproject.toml`，按需增加 Extra，不为模块单独发布或另建 Skill。兼容更新维护对应版本的资料并注明能力下限。新主版本或不兼容变更在同一 Skill 增加版本范围、差异和迁移说明，保留统一发行以来仍有项目使用的版本指南。0.x 的次版本也要检查兼容性。不要恢复合包前的独立包资料。

发版前与上一统一版本比较公开 API、配置、生命周期、异常及迁移。验证核心、单项、组合和全量安装，覆盖未安装可选 SDK 时的核心导入。更新 Skill 不代表升级消费项目。
