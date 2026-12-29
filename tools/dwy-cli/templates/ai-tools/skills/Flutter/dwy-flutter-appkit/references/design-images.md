# 界面与图片

先按 `version-resolution.md` 确认实际源码；下面的能力需在该源码查到后使用，不默认旧版支持。

## dwy_design

- 新项目查 `foundations/flutter/README.md`、`foundations/flutter/packages/edesign/lib/dwy_design.dart` 和 `foundations/flutter/examples/component_gallery/lib/starter.dart`。先确认实际解析路径与版本。
- `main()` 中等待 `EApp.initialize()`，根节点使用 `EApp`，指定支持的语言。保留 `liquid_glass_widgets` 默认外观，明暗跟随系统，可由宿主指定。导航和弹层使用玻璃，长列表保持实色。
- Flutter 3.50 基线下检查新库和 Playground 的依赖树，不引入独立 `cupertino_ui`。升级时核实上游对已弃用 SDK Cupertino 入口的使用，复测主题、国际化和文本选择。
- 列表分页使用 `EPagedList`。业务控制器和路由目的地归应用。上游依赖留在共享库，业务无需自行安装玻璃库或主题桥。
- `ESheet` 使用根导航时会覆盖底栏。返回结果使用面板 builder 的 context，避免弹出底层分栏页面。

按实际导出选择组件。已有能力满足需求时直接使用，禁止手写等价实现或再套同功能包装。

| 禁止在业务页面直接写 | 改用 |
| --- | --- |
| 裸 `CupertinoButton`、自绘按钮、`GestureDetector` 包文字当按钮 | `EButton` |
| 裸 `CupertinoTextField`、`CupertinoSearchTextField` | `ETextField`、`ESearchField` |
| 手写设置分组与行 | `ESettingsGroup`、`ESettingsTile` |
| 手写空态、加载、错误与重试 | `EStatusView` |
| 直接 `showCupertinoDialog` / `showCupertinoModalPopup` 做确认或底部面板 | `EDialog.confirm`、`ESheet.show` |
| 手写 `CupertinoPageScaffold` + 导航栏做玻璃页面 | `EScaffold` |
| 页面里重复定义控件外观 | `ETheme` 与上游默认样式 |

  以实际导出为准。分栏使用 `ETabScaffold`，日期使用 `EDatePicker`。缺少通用能力时在基础库封装，页面不直接调用上游。

## dwy_image

- 查 `foundations/flutter/packages/eimage/README.md`。来源、缩略解码和缓存用 `dwy_image`，默认加载和重试沿用玻璃库。
- 按产品/账户划分缓存 namespace；认证头不能代替账户隔离。同一命名空间的实例约束、退出账号时消费者移除与清理/释放顺序，以该版本契约为准。
- 临时文件保留至解码完成；释放实例不等于删除缓存。私有图片退出清理、重启与原生缓存行为需实际验收，Gallery 预览只证明其覆盖的界面。
