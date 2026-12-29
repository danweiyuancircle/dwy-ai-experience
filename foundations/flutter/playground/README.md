# Flutter Playground

使用同一个 [Flutter Playground](../examples/component_gallery/README.md) 查看场景、组件、工具和外观。应用入口为 [foundations/flutter/examples/component_gallery/lib/main.dart](../examples/component_gallery/lib/main.dart)。

在仓库根目录运行以下命令。选择 iOS 或 Android 可体验全部工具，选择 Chrome 可查看 Web 支持的示例。

```sh
cd foundations/flutter/examples/component_gallery
flutter pub get --enforce-lockfile
flutter run
```

生产包不依赖 Playground。组件演示使用 `package:dwy_design/playground.dart`，工具示例在应用内直接调用相应的基础包。
