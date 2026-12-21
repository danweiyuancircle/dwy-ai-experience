# 发布回归

独立基础库场景还验证自定义主干与标签、仅安装到已配置仓库、保留原钩子，以及实际推送对象和对应接入指南的匹配。

`python3 -m unittest scripts.tests.test_release_skills` 通过临时仓库覆盖 Apple 平台与共享模块、Vue、React、Python 和 Flutter 的版本检查、同步依据、已提交内容、附注标签及普通推送。

执行：`python3 -m unittest discover -s scripts/tests -p 'test_private_release.py'`。

| 测试 | 保护行为 |
| --- | --- |
| npm 工作区与独立包 | 根工作区禁止上传，独立包允许公开发布 |
| OIDC 发布入口 | npm/PyPI 使用短期身份，不使用长期发布 token |
| 基础库发版 | EUI、EUI React 和 EAPI 拉取完整历史后，首条命令检查发布标签对应的 Skill 同步记录 |
| GitHub 仓库访问 | 接受公开和私有仓库；无效响应、网络错误或无效仓库名时中止 |
| webhooks 集成 | 共享 CI 覆盖包测试、构建及依赖配置 |
| 完整性 | 修改真实产物字节后校验失败 |
| 外部文件清单 | 拒绝目录逃逸、未列出的包、无效标签和源提交 |
| 产物目录 | 拒绝空目录和环境文件 |

外部 GitHub 查询使用固定响应替身；摘要、文件与清单验证使用真实临时目录。真实仓库访问和发包下载由发布工作流及发布后的安装 smoke 验证。

## Apple 本地和云端验证

发布 SwiftPM 标签前，在 Apple Silicon 本机从仓库根执行 `foundations/apple/scripts/verify-macos.sh`。检查实际系统和工具链、模板生成、Swift 全量测试、macOS 26 arm64 编译，任一步失败都应停止发布。非原生 arm64 环境应直接失败。当前系统的运行结果不代表在最低支持系统运行通过。

继续执行 `foundations/apple/scripts/verify-ios.sh`，核对 SwiftPM 清单中每个 iOS 公开库目标均通过 iOS 18 模拟器和真机 SDK 的 arm64 编译。联合快照不再运行 Apple 编译，设备指纹的跨平台任务独立保留。
