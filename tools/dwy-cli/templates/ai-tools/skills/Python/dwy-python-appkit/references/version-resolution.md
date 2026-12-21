# Python 版本与源码定位

## 统一包版本索引

| 实际安装版本 | 适用资料 |
|---|---|
| dwyeapi 0.19.x | 先核对[框架下限和 PyJWT 迁移](eapi/guide.md)，保留 0.18.x 的迁移要求 |
| dwyeapi 0.18.x | 沿用下列模块指南。迁移须核对[微信查单返回类型](payment/guide.md)、[邮件核销](eapi/mail.md)及[固定窗口计数](eapi/guide.md) |
| dwyeapi 0.17.x | 沿用 0.16.x 模块指南，Apple 报表与评分新增可选模式 |
| dwyeapi 0.16.0 起的 0.16.x | [核心](eapi/guide.md)、[认证](auth/guide.md)、[支付](payment/guide.md)、[通知](notify/guide.md)、[Webhook 来源](webhooks/guide.md)、[设备](device-fingerprint/guide.md) |

按实际安装版本匹配，所有 Extras 共用同一行。后续 0.x 次版本验证兼容后可扩展范围，有破坏性变化则另列版本。未匹配、预发布或来源不明时核对实际源码和对应提交，不套用最新版。迁移时同时核对来源与目标版本。

## 定位实际安装版本

1. 确认应用实际使用的解释器/虚拟环境、启动方式及工作目录；使用该解释器检查，不用系统 Python 代替项目环境。
2. 查 `pyproject.toml`、实际锁文件（如 `uv.lock`）和项目已有的 path、workspace、Git、editable 或 source 配置。约束与锁定结果分别记录，未安装不能当作可运行。
3. 用该解释器的 `importlib.metadata.version("dwyeapi")` 核对已安装元数据，结合 `importlib.util.find_spec("dwyeapi")`、实际模块位置与发行记录中的 `direct_url.json`（如存在）确认来源。导入还可能被工作目录或 `PYTHONPATH` 遮蔽，不能只看版本号。
4. 在实际解析位置查公开声明、类型、实现及已有调用；editable/path 核对源码提交与相关未提交差异。元数据、模块 `__version__`、锁文件或导入路径不一致时先查清原因，不以一个版本字符串消除冲突。

实际环境源码优先于仓库 tag。已发布源码资料不足时，再查锁定的 Git 提交或该发行版本对应的 `dwyeapi@<版本>` tag，核对包子目录；不能用旁边仓库默认分支代替。没有可靠来源证据就说明未确认项，不猜 API，不为探测擅自安装或升级。

所有模块使用同一个 `dwyeapi` 发行版本。按任务核对 `foundations/backend-py/src/dwyeapi/` 下对应模块的代码、已选 Extras 和运行依赖。用项目解释器验证实际导入，区分安装、装配和端到端运行结果。日志不输出凭据。

## 上游版本提示

任务涉及 `dwyeapi` 时，在确认实际版本后查询 PyPI 的最新稳定版本，并报告当前版本、最新版本、主要变化、兼容性和升级建议。只使用官方稳定发行信息，不把预发布版或缓存版本当作最新版本。

版本提示只提供选择，不暂停任务，也不自动修改依赖。默认沿用项目当前版本继续处理；用户明确要求升级后，才更新约束和锁文件并执行对应回归。无法访问 PyPI 时说明未完成在线核对，不猜测版本。
