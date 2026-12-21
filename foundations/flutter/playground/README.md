# Flutter Playground

Flutter 的 Playground 统一入口。当前组件目录和交互示例位于 [examples/component_gallery](../examples/component_gallery/README.md)，公共演示能力由 `foundations/flutter/packages/edesign` 的 `playground.dart` 提供。

生产包不依赖 Playground。新增 Flutter 组件示例时，优先扩展 `examples/component_gallery`，并同步对应 package 的测试和文档。
