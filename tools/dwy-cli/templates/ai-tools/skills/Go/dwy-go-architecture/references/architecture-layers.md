# 应用四层架构

Python、Go、Vue、Android、Flutter、HarmonyOS、iOS、macOS 应用统一采用 App → Features → ProdBiz → SharedKit。箭头表示允许的依赖方向，可向下跨层。

| 层 | 职责 | 允许直接依赖的层 |
| --- | --- | --- |
| App | 启动、配置、依赖注入、路由挂载、生命周期和跨功能协调，不写业务规则 | Features、ProdBiz、SharedKit |
| Features | 按产品功能组织页面、接口、状态和功能专属逻辑。产品内共用的业务 UI 也属于本层 | ProdBiz、SharedKit |
| ProdBiz | Product Business，本产品跨功能共享的模型、协议、规则、业务服务和产品级适配 | SharedKit 的非 UI 能力 |
| SharedKit | 跨产品可复用的组件、网络、存储、日志、工具及登录、支付等通用封装，不含产品策略 | 无其他应用层 |

## 归属与依赖

- 单个功能使用的代码留在该功能内。多个功能共用且依赖本产品语义的逻辑归 ProdBiz。换一个产品只需提供配置或实现协议就能复用的基础能力归 SharedKit。调用频率不能决定归属，按实际复用需求抽取。
- 例如购买页和交互状态归 Features，会员权益和商品映射归 ProdBiz，支付 SDK 的通用封装归 SharedKit。App 装配服务并协调页面跳转。
- 禁止反向依赖、循环依赖和不同 Feature 直接互引。跨域使用契约，由 App 注入实现或协调调用。ProdBiz 不依赖页面、导航或 UI 状态。SharedKit 不引用产品模型、业务单例或路由。
- 直接复用通用组件和工具，不增加纯转发包装。已有产品鉴权、业务客户端、会员策略等必须复用，不得通过底层接口绕开。

## 目录与评审

- 新建同级目录按 App、Features、ProdBiz、SharedKit 命名，按名称升序即为依赖顺序，不加数字前缀。平台有命名惯例时使用对应写法，如 `prod_biz`、`shared_kit` 或 `prod-biz`、`shared-kit`。
- 按平台惯例拆包，不增设第五层，不强制四个目录或独立模块。外部基础库可直接承担 SharedKit，独立库只实现自身职责，不建空层。
- 存量项目先映射现有结构，新增代码按职责归层。评审同时核对依赖声明、源码引用和实际调用，报告已有冲突，仅在授权范围内迁移。
