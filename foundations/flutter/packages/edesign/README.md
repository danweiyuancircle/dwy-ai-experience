# dwy_design 0.3.0

业务导入 package:dwy_design/dwy_design.dart。玻璃渲染、按钮材质和弹簧动效委托给 liquid_glass_widgets 1.35.0。图标使用 cupertino_icons。应用示例见 [foundations/flutter/examples/component_gallery/lib/starter.dart](../../examples/component_gallery/lib/starter.dart)。

| 场景 | 公开能力 | 调用约束 |
| --- | --- | --- |
| 启动与外观 | EApp、ETheme | 预热一次，默认跟随系统。国际化委托来自 SDK，共享控件默认提示为中文 |
| 导航 | EScaffold、EBarAction、EToolbar、ETabBar、ETab、ETabScaffold | ETabBar 由业务持有选中状态。栏目顺序和数量保持稳定，EApp.push 进入最近的导航栈，重复选择当前栏目返回根页面 |
| 操作 | EButton、EMenu | 按钮等待异步动作结束，业务处理失败。图标按钮需要可读名称 |
| 输入 | ETextField、ESearchField | 表单负责规则和提交，控制器由创建者释放。ETextField 同步控制器改值并按配置校验，程序改值不触发 onChanged，表单重置仍回调初始值 |
| 选择 | ESwitch、ESegmentedControl、ESlider、EStepper、EChip | 受控值由页面更新，多个 EChip 可组合多选 |
| 列表 | ESettingsGroup、ESettingsTile、ESwipeActions、ESwipeAction | 分组默认实色。侧滑展开按钮，删除确认由业务决定 |
| 数据 | EPagedList、EStatusView | 从第 1 页开始，下拉刷新，显式加载下一页。load 抛 Exception 时保留旧数据并允许重试。替换查询时换 key |
| 反馈 | ESheet、EDialog、EToast、EBadge、EProgressIndicator | 面板和选择器覆盖底栏，使用面板内的 context 关闭。关闭面板返回 null，取消确认返回 false。先判断 mounted 再使用异步结果 |
| 选择器 | EPicker、EDatePicker | 初始值必须属于选项。日期结果为本地零点，取消保持原值 |

EScaffold 经 MediaQuery 提供顶部和底部留白。ListView 使用默认 padding 即可。自定义布局用 SafeArea；手动设置滚动内边距时保留系统及栏位高度。表单可用 maxContentWidth 限宽。
