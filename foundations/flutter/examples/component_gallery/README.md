# Glass Playground

在 foundations/flutter/examples/component_gallery 执行 flutter run，使用 lib/main.dart 进入场景、组件、外观。移动端指定 -t lib/starter.dart 可运行最小骨架。两者只使用内存数据。

- 场景：搜索目的地或笔记，新增、修改、选择日期、取消或保存。左滑后明确确认删除。
- 组件：按中文名、Glass 名称或 E API 搜索，可按 7 个分类筛选 85 个上游入口。单项演示与正式封装分开标识，主题、作用域和转场也在目录中。5 个组合示例包括按钮与反馈、选择与进度、输入与日期、分页列表、图片与标记。切换栏目保留详情，再点当前栏目回到根页。
- 外观：系统、浅色、深色。长列表保持实色，玻璃主要用于导航和操作。
- Web 单独注册 Android SDK 提供的 Droid Sans Fallback 字形，避免中文缺字。字体许可见 foundations/flutter/examples/component_gallery/assets/fonts/LICENSE。示例图片使用 foundations/flutter/examples/component_gallery/assets/sample.png。

## 测试

foundations/flutter/examples/component_gallery/test/playground_test.dart 覆盖 375 × 812 逻辑像素下目录搜索、多选日历、五组组合示例进出、深色切换、行程编辑与跨栏保留。foundations/flutter/examples/component_gallery/test/starter_test.dart 验证应用骨架的跨页状态联动与系统返回。
