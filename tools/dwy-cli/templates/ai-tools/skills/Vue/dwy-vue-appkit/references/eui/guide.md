# EUI 基础组件

按[版本与源码定位](../version-resolution.md)核对安装包。读取包根目录中的 `dist/component-manifest.json` 定位组件，再查看公开入口的声明文件。用 `@dwydev/eui/charts` 和 `@dwydev/eui/motion` 前先检查可选依赖，避免在入口文件静态加载。

| 资料 | 何时读 |
| --- | --- |
| [表单](shared/form.md) | EForm、校验与表单对话框 |
| [弹层](shared/overlay.md) | Dialog、Sheet 与展示状态 |
| [Reka 绑定](shared/reka.md) | primitives 的 model 绑定 |
| [配置与主题](shared/config-theme.md) | EConfigProvider、主题与本地化 |
| [接入指南](eui-integration-guide.md) | 根 Provider、样式和项目装配 |
| [后台设计](eui-design-guide.md) | 中后台界面 |
| [落地页设计](eui-landing-design-guide.md) | 落地页 |

## 源码与接入

先查实际包声明、运行产物及现有调用。slots 等信息不足时，再查对应来源的源码；发布包可补查 `@dwydev/eui@<实际版本>` tag 的 `foundations/web/eui/src/`，Git/workspace/patch 则核对真实提交、修改和构建产物，不优先 clone 同版本 tag。

核对根 EConfigProvider、locale、样式、peer 依赖及主题，准确确认 props、emits、slots 和生命周期。文档与实际代码冲突时以真实依赖为准；未安装或资料不足时报告缺口，不猜 props 或自动升级。共享设计资料中的示例也须按项目实际 API 调整。
