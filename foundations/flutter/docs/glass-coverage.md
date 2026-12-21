# Flutter Glass 覆盖范围

组件实现见 [设计库](../packages/edesign/README.md)，入口见 [组件目录](../examples/component_gallery/lib/catalog.dart)。上游 1.31.0 的 Widget Catalog 有 85 个主条目，包含构造方式、转场和渲染支持能力。目录按主条目匹配，不把所有变体作为独立控件计数。

| 分类 | 主条目 |
| --- | ---: |
| 容器与列表 | 11 |
| 交互控件 | 12 |
| 输入与选择 | 10 |
| 页面与导航 | 18 |
| 浮层与菜单 | 12 |
| 反馈与特效 | 6 |
| 主题与渲染 | 16 |

页面只标出已提供的 E 对应入口。上游演示只在 Playground 依赖图中使用，并不意味着已封装 85 个产品组件。组合页可体验分页、图片和多个 E 组件协作。

## 验证

foundations/flutter/packages/edesign/test/gallery_test.dart 从本机解析到的包读取 README，逐项检查名称和分类顺序，再逐个挂载和卸载。foundations/flutter/examples/component_gallery/test/playground_test.dart 验证分类、搜索、详情及场景流程。移动端需另测 GPU 质量、手势和系统返回。
