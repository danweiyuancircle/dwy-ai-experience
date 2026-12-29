# Vue 版本与源码定位

## 统一包版本索引

| 实际安装版本 | 适用资料 |
|---|---|
| EUI 4.0.0 起的 4.x | [基础组件](eui/guide.md)、[工具](ekit/guide.md)、[后台](eadmin/guide.md)、[认证](eauth/guide.md)、[支付](payment/guide.md) |
| EUI 5.0.x | [默认 Blue 与入口迁移](eui/v5.md#默认入口与组件变化)，无 AI 子入口 |
| EUI 5.1.x | [默认 Blue](eui/v5.md#默认入口与组件变化)和 [AI 组件](eui/v5.md#ai-组件)，长文本仍用管理组件 ERecordEllipsis |
| EUI 6.x | [6.x 分段单选迁移](eui/v6.md)、[页面模板](eui/frontend-page-patterns.md)。其余沿用 5.2.0 接入方式 |
| EUI 5.2.0 起的 5.x | [5.2.0 接入与迁移](eui/v5.md#从-51x-升级到-520)、[页面模板](eui/frontend-page-patterns.md)、[AI 组件](eui/v5.md#ai-组件)。已移除 ERecordEllipsis |

5.x 和 6.x 共用[后台交互](eui/eui-blue-admin.md)、[工具](ekit/guide.md)、[认证](eauth/guide.md)和[支付](payment/guide.md)。较新指南提到的组件、插槽和组合函数仅在安装版本已导出时使用。

4.x 保持当前实现。4.2.0 引入的 Blue 是可选入口，已使用 `@dwydev/eui/blue` 的项目继续配套使用 `@dwydev/eui/blue/theme`。只有明确迁移到 5.x 时才替换这些路径。上游最新版本仅用于提示，不决定选读哪一行。

只查匹配的版本行。若同一主版本出现不兼容变更，按实际发布边界拆分版本范围。未匹配、预发布或来源不明时直接核对安装产物和对应提交，不套用最新版。迁移时同时核对来源与目标版本。

## 定位实际安装版本

1. 从实际消费应用或 workspace 成员出发，查 `package.json`、项目锁文件及 `pnpm-workspace.yaml`；同时核对 catalog、overrides、workspace/link/file、补丁与构建别名。声明范围与 catalog 只是约束，不是安装结果。
2. 从该调用方的解析上下文定位包公开入口，再定位实际包根目录；pnpm 下跟随符号链接确认真实目标。不要仅检查 monorepo 根目录的同名包，不假定 Node 和 Vite alias 指向同一份代码。
3. 通过实际文件路径读取包根 `package.json`，核对 name、version、exports、types、peerDependencies 与相关源码/产物。不要依赖 `require('@dwydev/eui/package.json')` 等未公开子路径，包的 exports 可能禁止访问；dist manifest 同样应从实际文件路径读取。
4. registry 依赖核对锁定版本和来源；Git 依赖核对锁定提交与子目录；workspace/link/file 核对实际源码、提交、相关未提交修改及构建产物；patch 依赖同时读生效补丁。同版本号不能证明代码相同，源码已改也不能证明消费方使用的 dist 已重新构建。

以项目实际解析的声明和运行代码为先，manifest 仅用于导航；缺少 manifest 不等于版本较旧，也可能是源码依赖或产物不完整。公开 API 从 exports/types 及其声明定位，不使用未导出的内部接口。

只有实际包内资料不足时，再查对应发布版本/tag 或锁定提交的仓库源码；旁边的 dwy-shared checkout 必须确认同源同提交，不能因目录存在就使用。包未安装或锁文件与解析目录不一致时，说明缺口，按项目授权的依赖安装/构建流程核对后继续；不自动升级、删锁文件或加 overrides 来匹配文档。

Kit、Admin、Auth、Payment 与基础组件共享 `@dwydev/eui` 版本。发布源码对应 `@dwydev/eui@<版本>` 标签。核对 peer、主题和 Provider，分别报告工具链、构建和浏览器验证结果。

## 上游版本提示

任务涉及 `@dwydev/eui` 时，在确认实际解析版本后查询 npm 的最新稳定版本，并报告当前版本、最新版本、主要变化、兼容性和升级建议。只使用官方稳定发行信息，不把预发布版或缓存版本当作最新版本。

版本提示只提供选择，不暂停任务，也不自动修改依赖。默认沿用项目当前版本继续处理；用户明确要求升级后，才更新约束和锁文件并执行对应回归。无法访问 npm 时说明未完成在线核对，不猜测版本。
