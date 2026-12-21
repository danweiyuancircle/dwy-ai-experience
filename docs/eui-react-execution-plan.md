# EUI React 执行计划（@dwydev/eui-react）

首批实现范围为可独立接入的 React 网站组件与 Playground。Admin 暂缓，保留 Vue 包备用。目标是让新应用用 React EUI 完成现有 Vue EUI 的业务场景，存量应用可以逐个迁移，最终只维护一套 React UI 和一套通用 TypeScript 逻辑。

## 1. 先确定三条边界

- **应用只描述业务。** 普通列表页提供查询函数、列、行标识、筛选条件及操作。EUI 处理分页交互、加载、空态、错误、重试和弹窗生命周期。接口地址、权限、业务校验与保存结果由应用决定。
- **基础控件薄，常用流程完整。** shadcn/ui 源码留在库内，保留其组合能力和无障碍行为。对外只提供一套 E 组件。简单组件能直接命名导出就不加渲染层，重复出现在应用里的组合才做场景组件。
- **独立发行，逐应用替换。** 新包 `@dwydev/eui-react` 放在 `foundations/web/eui-react/`，包内所有 React 模块共用一个版本。原 `@dwydev/eui` 留给 Vue 存量项目及回滚使用，不改名、不覆盖、不强制升级。仓库当前 EUI 单包规则描述的是 Vue 包，实施时先补明 React 独立发行边界。

### 从底层向上建立依赖

1. **通用能力与设计变量**。纯 TypeScript、语义色、主题、尺寸与状态约定，不能引用 React、Vue 或业务模块。
2. **shadcn/ui 基础实现**。用官方 CLI 安装并记录源码指纹，依赖精确锁版。由上游管理样式、键盘、焦点和浮层行为。保留上游源文件边界，避免业务逻辑散进上游代码。
3. **E 基础控件**。统一命名、默认值、数据形状、受控接口和可访问性。单个控件不感知业务接口、路由或全局 store。
4. **场景组件与 Hook**。组合 E 控件，实现选项加载、表单提交、分页查询、确认反馈等可重复流程。展示组件与请求编排可以单独测试。
5. **业务模块**。账户、支付使用下层能力，通过应用提供的函数接入业务。禁止下层反向依赖。

### Design Token 先遵循 shadcn/ui，再补 EUI 约定

以 [shadcn/ui Theming](https://ui.shadcn.com/docs/theming) 和 [components.json](https://ui.shadcn.com/docs/components-json) 为基线。初始化启用 CSS 变量。沿用 `:root`、`.dark` 和 Tailwind 4 的 `@theme inline` 映射，组件只消费语义变量。主题换肤只改变量值。

| 层次 | 约定 | 验收 |
|---|---|---|
| shadcn/ui 语义 | 保留 background/foreground、card、popover、primary、secondary、muted、accent 及对应前景色，沿用 destructive、border、input、ring、chart、sidebar 和 radius | 原生组件与 E 控件并排验证，两套明暗主题下表面、文字、焦点及弹层一致 |
| EUI 扩展 | 沿用现有 success、warning、info、error、identity 及各自前景色。destructive 用于危险操作和无效输入，error 用于错误状态展示 | 错误提示、删除按钮和状态标签分别验收，颜色之外还有文字或图标 |
| 组件规格 | 统一按钮、输入、选择器同尺寸的高度、间距、图标和焦点，统一表格密度、弹层层级与动效。优先复用现有工具类，只有跨组件且需随主题变化的值才新增变量 | 同一表单和工具栏按尺寸逐组对齐，验证禁用、加载、校验、键盘及减少动态效果偏好 |

基线取自 `foundations/web/eui/src/theme/tokens.css` 和 `foundations/web/eui/src/theme/dark.css`。现有 CSS 的基础 radius 为 0.625rem，实际 radius-md 减去 2px，与设计指南对 rounded-md 的标注有差异。P1 核对计算样式并记录最终尺寸，避免把基础值当成控件圆角直接迁移。

## 2. 第一项交付是复用清单

以下依据现有源码导入关系初筛。复用分为共用源码、共用 npm 依赖和共用行为规范。能直接共用的文件留在原位，两包构建时引用同一实现。只有混合文件才拆分，不复制一份 React 版本，不另发工具包。

| 能力 | 现有位置或依赖 | 执行动作 |
|---|---|---|
| 请求 | `foundations/web/eui/src/kit/request/`，axios | 共用客户端、响应解包、请求头、令牌刷新和错误类型。保留插件顺序、并发刷新及失败语义，按应用创建客户端 |
| 日期、查询参数、脱敏、校验 | `foundations/web/eui/src/kit/{date,qs,masking,validators}/`，dayjs、qs、zod | 直接复用叶子模块和已有用例。校验规则与表单控件分离 |
| 文件 | `foundations/web/eui/src/kit/file/index.ts`，file-saver | 共用下载、保存和大小格式化。验证浏览器 API 访问时机、下载失败、文件名及可选依赖 |
| 样式与展示 | `foundations/web/eui/src/utils/`、`foundations/web/eui/src/theme/`，cn、class-variance-authority | React 使用官方 CLI 引入的 cn，共用状态色、转义、主题变量、暗色和可复用的变体定义。剥离 Vue 类型，核对 Tailwind 扫描范围 |
| 存储、Cookie、复制 | `foundations/web/eui/src/kit/{storage,cookie,copy}/` | 将 storage、cookie、copyText 与 VueUse、ref、watch 分开。保留 js-cookie 和现有键名、序列化、异常行为。React 只为实际用到的订阅编写 Hook |
| 认证 | `foundations/web/eui/src/auth/api.ts`、`foundations/web/eui/src/auth/account/password.ts` | 共用认证 API、凭据校验和密码规则。会话里的 shallowRef、computed 改由 React 侧 Zustand 管理。拆出含 Vue Component 的展示类型 |
| 支付 | `foundations/web/eui/src/payment/model/` | 共用订单类型、状态、过期时间和金额相关既有规则。把 constants 对 kit 总入口的 now 引用改为直接引用日期模块。轮询、取消、卸载清理由 React 绑定 |
| 表格、图表、轮播、表单 | TanStack Vue 适配器、Unovis Vue、embla-carousel-vue、vee-validate | 复用列语义、分页规则、数据转换、Embla 核心及校验 schema。核对已有底层核心版本，再按试点需要选 React 适配器。禁止把 Vue 适配器带入 React |
| 组件与生命周期 | Reka UI、VueUse、Vue Router、motion-v、Vue SFC | 保留交互约定、测试场景与视觉规范。用 shadcn/ui 和 React 实现，路由由宿主接入 |

**特别注意**，`foundations/web/eui/src/kit/index.ts` 同时导出 Vue Hooks。React 不能从该总入口取工具。拟提供 `@dwydev/eui-react/core`，只暴露已验证的框架无关能力。先从现有叶子文件复用，确需拆分的逻辑放在两包都可构建的内部源码目录。各包构建时产出自包含的 JS、声明和 CSS，发布包不得引用仓库相对路径、对方包或未发布的工作区依赖。Vue 入口和已发布版本保持可用。可选依赖不得因聚合导出变成安装前提。

验收时同时检查源码、生成的 JS、声明文件和实际安装依赖树。纯工具用例只维护一份，补上无 Vue、无 React 的导入测试。浏览器专属方法在调用时验证环境和真实失败路径。两个框架各自验证绑定和卸载。

## 3. 公开接口与默认行为

| 拟议入口 | 责任 |
|---|---|
| `@dwydev/eui-react` | EConfigProvider、基础控件、表单与反馈，禁止导入后台、认证、支付、图表 |
| `@dwydev/eui-react/core` | 已通过隔离测试的通用工具，业务模块也从同一源码取用 |
| `@dwydev/eui-react/theme` | 沿用现有主题，检查样式是否依赖 Vue 特有选择器 |
| `@dwydev/eui-react/auth`、`@dwydev/eui-react/payment` | 登录、账户、API Key、收银台等，按功能拆分重入口 |
| `@dwydev/eui-react/charts`、`@dwydev/eui-react/motion` | 按需加载，试点未使用时不引入依赖 |

### 配置优先的组件设计

**给常用场景合理默认值，差异用配置表达，结构变化用 React 组合。** 同一能力只提供一套公开入口。普通用法无需手动拼装子节点，复杂用法无需复制组件实现。

- 可枚举差异用类型明确的属性，如 size、loading、clearable。数据映射优先约定 label/value，现有字段不一致时允许指定取值方式。避免在每个页面重复转换。
- 重复结构用有类型的配置，如 options、columns、fields。相同的格式化、校验、空值、禁用和反馈由库处理。互斥模式用联合类型约束，避免互相冲突的布尔开关。
- 非标准布局用 children 或局部渲染函数。自定义只替换内容，键盘、焦点、表单提交和错误提示仍由组件管理。复杂联动留在应用，不引入表达式脚本或通用页面解释器。
- 每个组件交付三个可运行示例，分别覆盖最小配置、常用配置和自定义内容，附默认值、受控行为、异常和可访问性测试。上层用例发现重复操作时，先判断应由哪一层吸收。

### 用应用侧接入成本验收封装

| 场景 | 应用传入 | EUI 完成 |
|---|---|---|
| EConfigProvider | 根节点挂一次，按需设语言、尺寸、主题、浮层容器 | 统一默认值、层级、日期文案、反馈和移动断点，弹层继承当前主题 |
| EButton | 文案、操作、变体、loading | 尺寸、图标间距、忙碌时禁用和可访问名称约束 |
| ESelect | options、value、onChange | 触发器、选项、键盘、清空、空态。按场景补分组、多选和远程搜索，旧请求不得覆盖新结果 |
| EFormDialog | 标题、fields 或自定义内容、校验、异步保存函数 | 确认取消、校验定位、防重复提交、失败保留输入、成功关闭、焦点归还 |
| 危险操作 | 操作名称、目标、执行函数 | 明确确认、等待、防重复、失败可重试。取消不执行，成功才通知刷新 |

沿用 E 命名与业务语义，采用 React 的 value/onChange、open/onOpenChange、children 和渲染函数。受控值只有一个来源。常规场景无需应用拼装 shadcn 子节点、创建 store、接入第二套主题或复制状态判断。自定义单元格和弹窗内容可以直接组合，避免把整个页面变成配置语言。

### Zustand 的使用范围

- 组件内部开关、输入草稿留在局部。跨组件共享的主题偏好等状态按业务域建 store。页面实例之间默认隔离。
- 用 Zustand vanilla store 工厂按 Provider 实例创建，React 通过 selector 订阅。多应用和服务端请求不得共用可变单例。提供稳定的业务 Hook，应用不依赖内部 store 结构。
- 请求仍走原有客户端。服务端数据只保留一份，不把所有请求结果同步进全局 store。登出和切换账户时清除对应会话及范围内状态，丢弃过期响应。
- 仅持久化明确需要的偏好，按应用、用户、页面区分。凭据不写入通用持久化层。验证多实例、卸载、StrictMode 重挂载、存储不可用及账号切换。

### 视觉和上游更新

本轮按用户确认的 shadcn/ui 官方文档风格直接实现，跳过出图。主题沿用现有语义色，真实浏览器验证键盘、焦点、窄屏和错误状态。

将 shadcn 源码和 EUI 自有行为分目录维护，记录组件来源、样式、CLI 版本及许可证。升级先用 CLI 的 dry-run 和 diff 核对差异，按组件合入，保留本地可访问性修复。消费方只安装 EUI，无需运行 shadcn CLI。第三方区块逐项核查许可，不默认纳入基础库。

## 4. 实施顺序与退出条件

| 阶段 | 工作 | 进入下一阶段前必须满足 |
|---|---|---|
| P0 基线 | 从现有 exports、组件清单、测试和实际消费项目导入点建立迁移表，记录使用项目、场景、优先级、替代 API、测试和阻塞项。测现有 Vue 最小页和列表页 | 明确首个试点、首屏 JS/CSS、安装树、接入代码基线和未使用项。明确新包与备用 Vue 包的边界，记录现有 Vue 安装基线 |
| P1 工具与主题 | 先补纯工具测试，拆分混合模块。建立独立包、构建、声明、主题映射、尺寸清单及安装样例 | 纯工具无框架引用，React 安装树不含 Vue，原 Vue 入口回归通过，明暗变量和尺寸有可核对的清单 |
| P2a 原生基础 | 按需引入 shadcn/ui 源码，接入主题与 Provider，先覆盖按钮、输入、选择、弹层和反馈所需的底层能力 | 校验原生控件主题、焦点、键盘及浮层，记录与上游差异 |
| P2b E 控件 | 按钮与输入先行，再做选择、表单字段、弹窗、表格等。每个控件提供最小、常用和自定义示例 | 使用者只需安装、引入样式、挂 Provider。无须导入 shadcn 内部组件，受控与非受控模式分别验证 |
| P2c 场景组合 | 用下层组件完成表单弹窗、查询分页、确认反馈和多实例状态。只在需要共享状态的场景使用 Zustand | 普通用法只需字段、列和业务函数。自定义渲染无需重写加载、错误和焦点行为 |
| P3 网站试点 | 画廊商店组合示例，公开组件完成筛选、详情、收藏。Playground 汇总组件、源码及接入说明 | 真实 tarball 在仓库外独立安装、类型检查、构建和渲染，验证桌面与移动端 |
| P4 补齐业务 | 按真实使用频次推进认证与账户、上传、支付、图表、动效及其余组件。每批同步示例、迁移表和包验证 | 每个在用场景都有等价实现或经确认的替代路径。认证覆盖过期、刷新失败和登出。支付覆盖取消、超时、服务端确认与轮询清理，注明真实交易验证范围 |
| P5 逐应用切换 | 先选低风险应用，以独立页面或应用为边界灰度，保留旧部署和锁定版本。出现权限、数据、关键交互或性能回归时切回旧部署 | 逐项核对消费项目、动态引用、构建与线上反馈。所有在用场景完成迁移，回滚演练通过，业务方确认后转为备用 |
| P6 完成替换 | 核对活跃应用均已使用 React 包，Vue 包转为备用，保留源码、历史包、标签和恢复说明 | React 项目无需 Vue 包即可独立安装运行。验证回滚路径，不自动删除旧包或旧版本 |

P3 与常用非 Admin 模块先落地，P5、P6 需消费项目另行安排。若试点仍需要业务页面重复编排分页、错误处理和弹窗，或依赖隔离失败，优先修正公共接口和打包方式，暂缓批量移植。

## 5. 发布和回归

1. 在 `foundations/web/eui-react/package.json`、`foundations/web/eui-react/CHANGELOG.md` 和 `.github/workflows/publish-eui-react.yml` 独立维护 React 包。参考 `.github/workflows/publish-eui.yml` 的校验顺序，接入工作区与发布检查脚本。使用仓库 pnpm、Vite ESM、类型声明和组件清单，React 与 React DOM 为 peer。所有 React 业务子入口随同一包发布。
2. **区分安装和打包。** 实际 tarball 必须可在无工作区别名的 React 项目安装。检查依赖树、产物、类型声明和样式均不引用 Vue、Reka UI、VueUse 或旧包。只导入 core 时不得加载 React。反向验证原 Vue 消费项目无需安装 React。两包各自维护发布权限和 OIDC 绑定，实际发布前核实 npm 包名与组织权限。
3. 参考 `foundations/web/eui/scripts/smoke-admin.mjs` 和 `foundations/web/eui/scripts/smoke-auth.mjs` 为新包建立安装样例。检查 TypeScript、真实浏览器、样式、重复 React 实例、异步分块和首屏 JS/CSS。对照 P0 同条件基线。共享文件变化触发双端回归，发版分别执行。
4. 每批同步真实测试及 TEST_CASES、Playground、接入指南、变更记录和迁移表。新增 React AppKit Skill 与示例，Vue Skill 随备用包保留。修改已有设计或接入指南时同步对应 CLI 模板。
5. 新包使用 `@dwydev/eui-react@<version>`，与 Vue 包独立编号，校验标签、清单与变更记录，运行全模块测试、构建和 smoke:pack。只经 GitHub Actions OIDC 公开发布，发布后从 npm 回装验证。新增兼容能力按次版本规划，破坏安装或入口契约按主版本处理。试点先用本地包，不提前打标签。

## 6. 选型依据

2026-12-17 查询。版本用于说明调研基线，落地前核对锁文件及 peer 范围。三者均为 MIT，分发时保留相应版权及许可声明。

| 来源 | 查询版本 | GitHub Stars | 用途 |
|---|---|---:|---|
| [React](https://github.com/facebook/react) | 19.3.1 | 251447 | 组件与渲染 |
| [shadcn/ui](https://github.com/shadcn-ui/ui) | CLI 4.24.1 | 130834 | 组件源码与更新差异，CLI 版本不代表所有组件版本 |
| [Zustand](https://github.com/pmndrs/zustand) | 5.1.0 | 59133 | 跨组件状态，React peer 范围为 >=18 |

核对资料包括 [shadcn/ui 源码分发方式](https://ui.shadcn.com/docs)、[CLI 差异预览](https://ui.shadcn.com/docs/cli) 和 [Zustand 按实例初始化](https://zustand.docs.pmnd.rs/guides/initialize-state-with-props)。
