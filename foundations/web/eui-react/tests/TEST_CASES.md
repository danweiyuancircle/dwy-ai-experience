# EUI React 回归

| 文件 | 操作和判断 |
| --- | --- |
| foundations/web/eui-react/tests/admin-shell.test.tsx | 独立入口、侧栏分组和选中项、服务端渲染、Sidebar-07 轨道和当前子链接展开、固定顶栏与正文滚动区分离 |
| foundations/web/eui-react/tests/admin-table.test.tsx | 表头偏移限制在表格内、本页全选、跨页选择、键盘重排、数据减少时校正页码、远程分页不再切片 |
| foundations/web/eui-react/tests/admin-metrics.test.tsx | 零值、负增长、闰日区间及重复选择 |
| foundations/web/eui-react/tests/core.test.ts | 请求、日期相关工具入口、校验、脱敏、文件、查询串、Cookie、存储及站点状态隔离。检查值回读和不同实例互不影响，切换明暗时保持品牌色 |
| foundations/web/eui-react/tests/controls.test.tsx | 自动补全键入和选中、控件选择、清空前后下拉图标留位、表单值、远程搜索竞态、轮播键盘、标签、提及、问卷和水印转义 |
| foundations/web/eui-react/tests/scenes.test.tsx | 日期浮层入口、本地日期、清空和表单重置、闰年键盘跨月及逆序区间；表单提交失败和取消、表格和分页、文件、树、穿梭、布局与菜单 |
| foundations/web/eui-react/tests/site.test.tsx | Provider 内提示框、服务端静态渲染登录、支付和零值图表，不发起请求 |
| foundations/web/eui-react/tests/transactions.test.tsx | 登录拒绝后保留输入，凭据不自动签发，支付错单或渠道不符不触发成功，待支付显示渠道、订单号和本地二维码，终态移除二维码，取消关单不请求、卸载停止轮询 |
| foundations/web/eui-react/tests/presentation.test.tsx | 验证折叠受控状态、公告与进度语义、单张轮播和图表零值、负值与空状态 |
| foundations/web/eui-react/scripts/upstream.mjs | verify 比对官方源码指纹、CLI 及实际安装的直接依赖版本，出现偏差即失败 |
| foundations/web/eui-react/scripts/size.mjs | 生产构建按钮、日期、轮播、确认框、支付弹窗、后台布局和图表，检查各自没有带入无关的重依赖 |
| foundations/web/playground-react/tests/examples.test.mjs | 每个导航条目都有独立源码，站点接入说明与入口一致 |
| foundations/web/eui-react/scripts/smoke.mjs | 安装真实 tgz，检查 Vue 隔离、TS 声明、公开入口、服务端渲染、主题 CSS 和首屏产物，再用原样示例构建第二个站点 |

浏览器检查覆盖桌面与窄屏目录、明暗各七种配色、搜索、源码切换、收藏、作品弹窗、筛选。登录、凭据签发、真实支付和文件上传需要消费项目提供测试服务。
