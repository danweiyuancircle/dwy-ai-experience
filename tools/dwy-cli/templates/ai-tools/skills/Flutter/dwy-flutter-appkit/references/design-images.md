# 界面与图片

先按 `version-resolution.md` 确认实际源码；下面的能力需在该源码查到后使用，不默认旧版支持。

## dwy_design

- 新项目查 `foundations/flutter/README.md`、`foundations/flutter/packages/edesign/lib/dwy_design.dart` 和 `foundations/flutter/examples/component_gallery/lib/starter.dart`。先确认实际解析路径与版本。
- `main()` 中等待 `EApp.initialize()`，根节点使用 `EApp`。保留 `liquid_glass_widgets` 默认外观，明暗跟随系统，可由宿主指定。
- 组合 `EScaffold`、`ETabScaffold`、`EButton`、`ETextField`、`ESettingsGroup`、`EStatusView` 和 `EPagedList`，确认用 `EDialog.confirm`，面板用 `ESheet.show`。
- 业务控制器和路由目的地归应用。上游依赖留在共享库，业务无需自行安装玻璃库或主题桥。

## dwy_image

- 查 `foundations/flutter/packages/eimage/README.md`。来源、缩略解码和缓存用 `dwy_image`，默认加载和重试沿用玻璃库。
- 按产品/账户划分缓存 namespace；认证头不能代替账户隔离。同一命名空间的实例约束、退出账号时消费者移除与清理/释放顺序，以该版本契约为准。
- 临时文件保留至解码完成；释放实例不等于删除缓存。私有图片退出清理、重启与原生缓存行为需实际验收，Gallery 预览只证明其覆盖的界面。
