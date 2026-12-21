---
name: dwy-react-appkit
description: 已采用或明确选用 @dwydev/eui-react 的 React 网站开发、组件复用、主题和安装包验证。Vue 项目使用 dwy-vue-appkit。
---

# React 网站基础库

先检查消费项目锁定版本、已安装包的 exports、README 和声明文件。0.1.0 为首批接口，未核实 registry 版本前使用实际交付的 tgz，不假定已发布。

## 快速接入

1. 使用 React 19 和 React DOM 19。应用入口引入一次 `@dwydev/eui-react/theme`，文档根部挂载 EConfigProvider。组件样式已经编译；示例站点额外用 Tailwind CSS 4 处理布局，从 `@dwydev/eui-react/icons` 引用图标。品牌色由 EConfigProvider 的 preset 指定，动态切换使用 useTheme 的 setPreset。应用固定 EUI 版本并提交锁文件，升级 UI 只升级 EUI，禁止在应用内复制或同步上游组件。
2. 从 `@dwydev/eui-react` 具名导入 E 组件。先用 ESelect 的 options、EFormDialog 的 fields、ETable 的 columns 和 rowKey 配置常用场景。特殊内容用渲染函数和 children。不要复制组件内部的 Radix 交互。
3. useTheme 提供 theme 和 setTheme，受控模式同时提供 theme 和 onThemeChange。useToast 在 Provider 内调用，返回通知函数。主题使用语义变量，优先选择已有 preset。
4. 请求、校验、时间、文件、存储和脱敏走 `@dwydev/eui-react/core`。跨组件共享状态用按站点实例创建的 Zustand store。禁止在通用偏好中写入密码、令牌和明文密钥。
5. 账户、支付、图表和动效分别使用 /auth、/payment、/charts、/motion 子入口。登录和保存回调失败时抛出可向用户展示的错误。订单由宿主校验，服务端核对后才能显示成功。EPaymentCashier 默认在本地生成付款码，renderCode 仅用于自定义渲染。EUpload 只负责选择和前端校验，实际传输由应用处理。

## 验收

新站从 Playground 的画廊商店示例开始，按业务替换数据和品牌。核对键盘、窄屏、明暗主题、表单错误、取消及重新打开。独立安装验证不得依赖 monorepo 别名、Vue 或未发布的内部包。后台从 @dwydev/eui-react/admin 导入 EAdminShell、EAdminPage、EPageTable、EStatCard、EAreaChart。路由和权限留在宿主。图标侧栏使用 EAdminShell 的 layout="sidebar-07"，通过 children 配置子菜单。后台顶栏固定，菜单与正文独立滚动。多个页面共用 activeKey 时将路由传给 scrollKey，避免业务层调用 window.scrollTo。切页保持外壳常驻，保留真实链接与浏览器历史。远程表格传 pagination 和 pageSizes，避免本页排序误作全局排序。
