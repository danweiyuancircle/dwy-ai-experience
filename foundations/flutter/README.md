# DWY Flutter 基础库

iOS 和 Android 使用同一套 Glass 组件。设计、图片与 9 个非 UI 包共用一个 Dart workspace。见 [接入与迁移](docs/design-system.md)。

Playground 统一入口见 [foundations/flutter/playground/README.md](playground/README.md)。当前可运行组件演示为 `examples/component_gallery`。

## 当前内容

- `foundations/flutter/packages/edesign`：应用装配、导航、表单、弹层和独立的示例入口。
- `foundations/flutter/packages/eimage`：图片加载、缓存作用域、缩略解码与统一图片组件。
- `foundations/flutter/packages/elog`：日志分类、脱敏、轮转、落盘及导出。
- `foundations/flutter/packages/enetwork`：Dio 客户端、解码、取消、真实传输进度和文件提交。
- `foundations/flutter/packages/epreferences`：类型化偏好与作用域清理。
- `foundations/flutter/packages/esecure-storage`：产品/账户隔离的安全存储。
- `foundations/flutter/packages/edatabase`：Drift/SQLite 连接、生命周期与迁移测试示例。
- `foundations/flutter/packages/emedia`：无自定义 UI 的相册访问与系统选择器适配。
- `foundations/flutter/packages/epermission`：无界面的 iOS / Android 运行时权限，宿主按能力配置用途声明。
- `foundations/flutter/packages/eiap`：无界面的商店内购门面（当前适配 `in_app_purchase`），凭据由业务后端验证。
- `foundations/flutter/packages/esign-in`：Apple / Google 第三方登录凭据获取，identityToken 由业务后端验证。
- `foundations/flutter/examples/component_gallery`：移动应用骨架、旅行场景、7 类 85 个上游入口和 5 个组合示例。
- `foundations/flutter/docs/design-system.md`：默认规范、组件接口与定制方式。
- `foundations/flutter/docs/architecture.md`：四层边界与后续基础包接入位置。

上述包分别声明依赖，不会因使用一个按钮而引入网络、数据库或相册。工作区开发工具链为 Flutter 3.50.0 stable / Dart 3.14.0，来源与各包兼容范围见 `foundations/flutter/docs/development-baseline.md`。

消费项目使用 `dwy-flutter-appkit` Skill，入口位于 `tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-flutter-appkit/SKILL.md`。按任务读取引用资料，并逐包确认实际解析的来源、版本/提交与公开 API；Skill 和本总览更新不代表消费项目已升级，接入以实际依赖源码为准。

移动端约定支持 iOS 18+、Android 10+（minSdk 29）；实际原生插件、宿主工程及打包产物仍须逐项核对。targetSdk 与最低系统分开管理。

## 启动与检查

在仓库根执行：

~~~sh
bash foundations/flutter/verify.sh
cd foundations/flutter/examples/component_gallery
flutter run -d chrome
~~~

脚本检查锁文件、UI 和 Gallery 的格式、工作区静态分析、11 个包和 Playground 的测试。新检出缺少数据库示例生成文件时，先在 foundations/flutter/ 运行 flutter pub get，再在 foundations/flutter/packages/edatabase/ 运行 dart run build_runner build。原生插件需按实际项目验证，不能用 Widget 用例代替设备操作。

- [最小启动模板](examples/component_gallery/lib/starter.dart) 只依赖 dwy_design 和 Flutter SDK。运行时指定 -t lib/starter.dart。
- [组件示例](examples/component_gallery/README.md) 通过独立的 package:dwy_design/playground.dart 加载，生产入口不会导入演示代码。
- 设计与图片包均为 0.3.0，其他包版本不变。各包保留 publish_to: none，按包名和版本打 Git 标签。

## 应用按版本接入

工作区内统一解析。独立应用按包固定远端 Git 标签，提交应用锁文件，CI 执行 flutter pub get --enforce-lockfile。git 下的 path 指定远端包子目录，不要求本机检出共享仓库。

~~~yaml
dependencies:
  dwy_design:
    git:
      url: https://github.com/danweiyuancircle/dwy-ai-experience.git
      ref: dwy_design@0.3.0
      path: foundations/flutter/packages/edesign
  dwy_preferences:
    git:
      url: https://github.com/danweiyuancircle/dwy-ai-experience.git
      ref: dwy_preferences@0.2.0
      path: foundations/flutter/packages/epreferences
~~~

购买、登录、媒体和权限仍由宿主按业务提供配置并发起系统授权。仅使用 UI 不会自动加入这些插件。
