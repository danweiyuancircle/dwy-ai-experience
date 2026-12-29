# 组件测试

| foundations/flutter/packages/edesign/test 下的文件 | 判定 |
| --- | --- |
| navigation_test.dart | 受控玻璃底栏选择、切栏保留详情与独立栈，系统返回只退出当前详情 |
| controls_test.dart | 异步按钮防重，表单校验与限长，外部控制器改值、替换、重置及回调，禁用行阻止开关，分段映射，搜索清空，侧滑需明确操作 |
| selection_test.dart | 调整选择控件，受控值和进度随宿主更新 |
| overlays_test.dart | 菜单和提示、面板键盘避让与返回值、选择器阻止底栏切换且关闭后可切换、确认取消、单选取消、日期零点 |
| paging_test.dart | 有无标题时短列表均可下拉刷新并保留顶部安全区，第二页失败保留第一页，重试仍请求第二页，到底隐藏加载入口 |
| gallery_test.dart | 对照 1.35.0 README 的 7 组 85 个主条目逐项校验顺序、去重，在 375 × 812 下逐项挂载和卸载 |
