# iOS 设计规范与组件复用

- 评审自定义 `.glass`、`.glassEffect` 或 `.floating` 时，先确认它悬浮在哪块可见内容上，并检查父容器是否把样式传给无关子控件。系统导航、工具栏和 sheet 采用平台外观；表单、列表和弹窗内部操作使用标准控件。分别验证可见外形与命中范围。使用 AppleAppKit 时参照其 `apple/Docs/COMPONENT_SPECIFICATIONS.md` 的 Liquid Glass 适用范围。[Apple HIG · Materials](https://developer.apple.com/design/human-interface-guidelines/materials)

- 团队新 iOS 应用统一接入 AppleAppKit 的 `EIOSUI`（旧名 `DesignKitIOS`），先核对已发布版本、Package.resolved、实际 checkout 与公开接口，不能引用本机源码路径作为正式依赖。App、扩展、独立 scene 按实际使用链接产品并在各自根装配 `EControlTheme`；`EThemeManager` 仍只管理用户明暗偏好。既有项目按授权范围迁移，不因启用本 Skill 自动升级依赖或全量改写页面。
- 基础库已有且满足需求的按钮、输入、选择、表单、卡片与反馈必须直接使用，禁止为每个 E 组件再建同功能包装或复制实现。需要业务语义、产品样式或交互组合时，在项目 UI 层的 `BusinessUI/`（或既有同职责目录）封装业务基础组件，优先组合共享组件；共享组件不存在或不足以支撑业务效果时，允许用 SwiftUI/UIKit 自行实现所缺部分，UI 收敛到对应业务组件，不散写到页面。不必等到跨 Feature 复用才封装，也不提前创建无需求的包装。
- 反馈按 `dwy-apple-appkit` 的反馈组件选型处理。短暂反馈直接用 `EToast`，页内持续提示用 `EInlineNotice`，确认或必须关闭的错误用原生模态组件。
- 业务 UI 通过值、Binding、Text/Label 和动作回调接入；设备、账号、权益、持久化和任务所有权留在项目业务/装配层。`BizFoundation` 保持纯逻辑，不放业务 UI。通用缺口是否回流共享库按真实复用收益与改动成本判断，不强制先补库。
- 原生 NavigationStack/NavigationLink、TabView、List、toolbar、sheet、alert、分享与文件选择保留系统契约；Menu/Picker 的内部条目与系统认证品牌控件继续用原生或认证模块。不以“统一组件”为由机械替换所有 Button、重绘导航或认证品牌按钮。确有缺口时记录具体能力与调用场景，按架构 Skill 判断补基础库还是保留项目专用组件。
- 设计规范应写清默认主题、语义 token、组件变体和状态、输入/选择的绑定契约、可访问性及目标系统矩阵；项目文档保存具体品牌与默认值，Skill 只保存平台约束。
- 与 macOS 同用途的组件遵循 `dwy-apple-appkit` 的双端命名约定。`EIOSUI` 负责 iPhone 和 iPad 的触点、排版、导航、键盘与弹层呈现。iOS 库不能为共用外观而引入 AppKit 或 Mac UI 产品。
- 使用布局参考中的 pt、安全区、容器相对布局及三档宽度验收。原型尺寸不应变成页面固定宽高；长文案、Dynamic Type、iPad 尺寸类别与输入法属于组件契约。
- Menu 动作与 Picker 选值分开；保留原生 ButtonRole、Binding、tag、焦点与输入。组件不读取产品单例、持久化业务偏好、猜测成功或接管应用路由。
- 公共文案保留原生可本地化类型或 Text/Label builder，用户原文与已解析 String 分开；库资源使用所属 target 的 bundle。Environment 和本地化实现按可用的 Apple SwiftUI Skill 查证，不把回调或高频任务状态放进全局主题。
- 通用组件的版本分支、原生玻璃、减少透明度和动态字体适配集中在 `EIOSUI`；项目表达操作层级和 `eControlPlacement`，不在页面复制 `.glassEffect` / `.glass` 样式分支。内容卡不默认玻璃化，系统导航不重复叠材质。项目专属绘制确需新适配能力时先核对库接口，不用任意 View 包装器绕过边界。
- 遥控器方向盘、镜像控制等业务专用图形可在业务基础组件内自行适配，须记录具体文件、基础库缺口与验证边界；自行实现部分的系统适配、交互和可访问性由项目负责。模板的直接材质 API 仅通过 `BUSINESS_MATERIAL_SOURCES` 登记 `BusinessUI/` 下具体文件放行，平台依赖仍检查，禁止宽泛目录豁免或借此复制通用实现。空业务模板没有此类例外，既有项目按授权范围收敛散落的业务 UI。
- 展示、行为测试与最低/当前最新支持系统的实际交互分别验收；影响玻璃时覆盖 iOS 26 引入节点。模板的 `python3 -m unittest discover -s Tests -p 'test_*.py'` 检查版本、平台依赖、主题装配和通用材质边界，不能替代编译、语义审查和设备验收。候选或原型不标为稳定复用组件；基础库更新后各应用须更新锁定版本、重新构建并验证自己的入口。
