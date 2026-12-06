先按 [版本与源码定位](../version-resolution.md) 确认项目实际依赖，再读取本资料中的版本说明。

# dwy-wechatpay-notify

从 0.2.0 起，自有封装使用 E 前缀，例如 EWechatPayNotificationVerifier。旧版项目按锁定版本使用对应名称。

微信支付与退款通知验证；可选 FastAPI 路由需要显式 verifier 和持久 sink。

## 查找与使用

项目使用 0.1.1 时可阅读 [0.1.1 接入和示例](v0/0.1.1.md)；其他版本先查该版本的资料和代码，不把此快照当作其他版本的合同。

1. 检查项目锁文件和当前 Python 环境；用 `importlib.metadata.version("dwy-wechatpay-notify")` 查询实际发行版本，依赖范围不等于实际安装版本。未安装时不得假设可用或自动安装。
2. 在实际环境中检查 `dwy_wechatpay_notify` 的公开接口、类型及项目已有调用；editable 安装以实际源码为准。说明、实现或安装版本不一致时以运行代码为准。
3. 本索引基于仓库 0.1.1，能力与签名可能随小版本变化。精确版本源码位于仓库 `backend/packages/ewechatpay-notify`，文档为该目录的 `README.md`；只在确认其版本与消费项目一致时使用。缺少安装源码时查对应 `dwy-wechatpay-notify@版本` 标签，不能用默认分支冒充。
4. 在已有调用和该版本文档中核对配置、必需依赖、输入校验、失败处理及生命周期后接入。没有足够证据时说明缺口，不猜 API。

不要因为发现此库就改动项目依赖；新增依赖遵循项目选型规则。关联其他自有包时，从 `dwy-python-appkit` 按需读取对应资料。
