# 文档索引

日常接入从下表进入。各包的 API、测试清单和运行约束保留在对应包目录，历史验收证据统一归档。

| 内容 | 文档 |
| --- | --- |
| 私有源码与公开包分发 | [docs/private-distribution.md](private-distribution.md) |
| 仓库目录布局 | [docs/repository-layout.md](repository-layout.md) |
| CLI 同步、全局 Skills 覆盖与包内模板更新 | [docs/cli-sync.md](cli-sync.md) |
| 跨端认证入口 | [docs/auth.md](auth.md) |
| 后端认证装配与迁移 | [foundations/backend-py/packages/eauth/README.md](../foundations/backend-py/packages/eauth/README.md) |
| 网页认证组件 | [foundations/web/eui/docs/auth/README.md](../foundations/web/eui/docs/auth/README.md) |
| EUI 接入 | [docs/eui-integration-guide.md](eui-integration-guide.md) |
| 中后台设计规范 | [docs/eui-design-guide.md](eui-design-guide.md) |
| 落地页设计规范 | [docs/eui-landing-design-guide.md](eui-landing-design-guide.md) |
| 后端 Tasks 接入 | [docs/tasks-integration-guide.md](tasks-integration-guide.md) |
| 轻量周期执行 | [docs/periodic-integration-guide.md](periodic-integration-guide.md) |
| Apple 框架与示例 | [foundations/apple/README.md](../foundations/apple/README.md) |
| 邮箱密码客户端接入 | [foundations/apple/Docs/EMAIL_PASSWORD_AUTH.md](../foundations/apple/Docs/EMAIL_PASSWORD_AUTH.md) |
| Google 客户端接入 | [foundations/apple/Docs/GOOGLE_AUTH.md](../foundations/apple/Docs/GOOGLE_AUTH.md) |
| Claude Rules 机制参考 | [docs/claude/rules-loading.md](claude/rules-loading.md) |
| 技术讲解视频制作参考 | [docs/remotion-technical-explainer-replication-guide.md](remotion-technical-explainer-replication-guide.md) |
| 历史迁移与验收证据 | [docs/archive/README.md](archive/README.md) |

CLI 分发用的 skills、rules、hooks 源文件位于 `tools/dwy-cli/templates/ai-tools/`，不属于待清理的历史文档。
