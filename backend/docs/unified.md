# dwyeapi 0.16 统一发行与迁移

Python 3.11 及以上使用一个 dwyeapi 版本。仅安装 dwyeapi 时包含全部模块源码，按需安装下表的依赖后再导入对应模块。不要把旧包与统一版混装，旧包可能固定依赖旧版核心。历史版本保留在 PyPI，原发行包停止更新。

| 旧发行包 | 新 Extra | 旧导入前缀 | 新导入前缀 |
| --- | --- | --- | --- |
| dwy-auth | auth | dwy_auth | dwyeapi.auth |
| dwy-payment | payment，支付宝另加 alipay | dwy_payment | dwyeapi.payment |
| dwy-notify | notify | dwy_notify | dwyeapi.notify |
| dwy-apple-notify | apple | dwy_apple_notify | dwyeapi.notify.apple |
| dwy-email-notify | email-notify | dwy_email_notify | dwyeapi.notify.email |
| dwy-wechatpay-notify | wechatpay | dwy_wechatpay_notify | dwyeapi.notify.wechatpay |
| dwy-device-fingerprint | device | dwy_device | dwyeapi.device |

1. 在应用和各 workspace 成员中移除旧发行包、旧索引映射和版本覆盖。应用锁定一个准确版本，成员只声明所需 Extras。安装示例为 `pip install 'dwyeapi[auth,payment,alipay,notify,storage]==0.16.0'`。
2. 按表修改业务、测试、迁移脚本和动态导入字符串。数据库表名、缓存键、应用状态字段、回调路径及历史数据保持不变。原 dwy-webhooks 已拆分，按来源选 notify、apple 和 email-notify。
3. 更新锁文件，在干净环境执行 `uv sync --frozen` 与 `uv pip check`，再运行项目回归。回退时一起恢复原代码、依赖声明和锁文件。

payment 包含 wechatpay 和 notify。migrations 提供支付迁移及 Alembic。Apple 包含 IAP、ASC、评论、统计、评分。email-resend 用于发信，email-notify 用于事件接收。device 采用标准库，不增加第三方依赖。storage 提供 dwyeapi.storage 和 dwyeapi.downloads，tasks 提供后台任务。all 安装所有运行能力，dev 增加测试工具。

应用继续负责数据库迁移、鉴权策略、配额、业务事件和运行配置。导入模块不会自行启用收款、发送通知、采集设备信息或启动对账。
