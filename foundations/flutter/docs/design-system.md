# DWY Flutter 移动框架

新项目从这里接入。Flutter 3.50.0 stable，Dart 3.14.0，Android 10（API 29）与 iOS 18 起。设计与图片包均为 0.3.0，应用按 foundations/flutter/README.md 选择各包已发布的 Git 标签。

~~~mermaid
flowchart TD
  A[Assembly · 启动与依赖注入] --> F[Features · 页面与交互]
  A --> B[BizFoundation · 产品共享业务]
  F --> B
  F --> D[dwy_design · E 组件]
  F --> I[dwy_image · 图片]
  B --> S[Foundation · 按需选择网络与存储]
  D --> G[liquid_glass_widgets 1.31.0]
  I --> G
  I --> C[flutter_cache_manager]
  G --> SDK[Flutter SDK]
~~~

## 新项目从哪里开始

1. 用 Flutter CLI 创建移动宿主，设置对应的部署下限。移除默认模板的 Material 计数器与其测试，替换应用入口后再检查依赖。启动骨架见 [foundations/flutter/examples/component_gallery/lib/starter.dart](../examples/component_gallery/lib/starter.dart)，只需要 dwy_design。它演示双栏导航、设置联动与详情返回，设置仅保存在内存。
2. 本地接入时执行下列命令，环境变量 DWY_SHARED_ROOT 指向本仓库根目录。生产项目在源码推送后使用对应 Git 路径并固定经验证的提交。两个工作区包名相同，禁止混用或用 dependency_overrides 掩盖版本问题。

~~~sh
flutter pub add "dwy_design:{path: $DWY_SHARED_ROOT/foundations/flutter/packages/edesign}"
# 需要图片再安装
flutter pub add "dwy_image:{path: $DWY_SHARED_ROOT/foundations/flutter/packages/eimage}"
~~~

3. 应用层等待 EApp.initialize() 后启动 EApp。业务可传入亮度、语言和支持的语言列表。控件主题来自上游，默认 iOS 27。SDK 内置 Cupertino 仍用于宿主、导航及本地化，未安装独立 cupertino_ui。升级 SDK 时先核对上游对已弃用 SDK API 的适配。
4. 页面组合 E 组件与 Flutter 布局。Feature 之间由装配层连接，业务状态、持久化、权限、鉴权与路由目标留在项目。既有非 UI 能力可从 foundations/flutter/packages/ 的 enetwork、elog、edatabase 等按需选用，先核对解依赖结果。11 个包共享同一工作区，工作区内 dwy_network 自动解析到 dwy_log。独立应用本地 path 接入时见 [依赖说明](../README.md)。
5. 查 [设计库](../packages/edesign/README.md)、[图片库](../packages/eimage/README.md) 和 [交互示例](../examples/component_gallery/README.md)。全量验证在仓库根运行 bash foundations/flutter/verify.sh。

## 运行

~~~sh
cd foundations/flutter
flutter pub get
cd examples/component_gallery
flutter devices
flutter run -d chrome
# 将 DEVICE_ID 设为上一条设备列表中的移动设备标识
flutter run -d "$DEVICE_ID" -t lib/starter.dart
flutter run -d "$DEVICE_ID" -t lib/main.dart
~~~

原生构建使用完整 Xcode 27 与 JDK 17 或更高版本。若系统默认开发目录指向 CommandLineTools，先核实原生钩子所在环境能执行 xcrun --sdk iphonesimulator --show-sdk-path。编译 Android 时核对 Gradle 的 org.gradle.java.home，用户级配置可能覆盖 JAVA_HOME。

## 旧版迁移

| 旧调用 | 新入口 |
| --- | --- |
| CupertinoApp、EGlass.initialize / wrap | EApp.initialize 与 EApp，移除兼容桥 |
| DwyBrand、ETokens、ETheme.create | 上游 GlassThemeData.ios27，ETheme 查询当前外观 |
| DwyBarAction、导航栏单个 trailing | EBarAction、EScaffold.actions |
| showDwySheet、showDwyConfirmation | ESheet.show、EDialog.confirm |
| 直接使用 Cupertino 控件 | 使用对应 E 入口，先核对参数和回调 |
| CachedNetworkImageProvider | EImageSource.network，继续由 EImageCache 管理隔离 |

[上游版本与使用要求](https://pub.dev/packages/liquid_glass_widgets/versions/1.31.0) · [Flutter 渲染后端](https://docs.flutter.dev/perf/impeller)。渲染能力由平台和 GPU 决定。Web 用轻量玻璃，模拟器与 Web 都无法证明真机帧率。
