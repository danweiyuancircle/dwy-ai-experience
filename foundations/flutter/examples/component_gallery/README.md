# Flutter Playground

在 `foundations/flutter/examples/component_gallery` 执行 `flutter run`，通过底栏切换场景、组件、工具和外观。移动端指定 `-t lib/starter.dart` 可单独运行最小骨架。

- 场景：搜索目的地或笔记，新增、修改、选择日期、取消或保存。左滑后明确确认删除。
- 组件：按中文名、Glass 名称或 E API 搜索，可按 7 个分类筛选 85 个上游入口。单项演示与正式封装分开标识，主题、作用域和转场也在目录中。5 个组合示例包括按钮与反馈、选择与进度、输入与日期、分页列表、图片与标记。切换栏目保留详情，再点当前栏目回到根页。
- 工具：选择示例，在详情页执行操作并查看结果。登录资料使用本地姓名合并，不发起真实授权。内购不在演示范围内。
- 外观：系统、浅色、深色。长列表保持实色，玻璃主要用于导航和操作。
- Web 单独注册 Android SDK 提供的 Droid Sans Fallback 字形，避免中文缺字。字体许可见 foundations/flutter/examples/component_gallery/assets/fonts/LICENSE。示例图片使用 foundations/flutter/examples/component_gallery/assets/sample.png。

## 工具示例

| 工具 | 实际调用 | 操作与数据范围 |
| --- | --- | --- |
| 网络请求 | EHttpClient | 仅访问本机临时回环服务，检查错误 JSON 仍保留 503 状态码 |
| 日志脱敏 | ELogger | 临时文件写入后读回，核对脱敏标记并清理 |
| 数据库 | EDatabase | 临时 SQLite 文件中新建表和记录，读回核对后关闭并清理 |
| 偏好设置 | EPreferences | 计数保存在 Playground 专用作用域，重启后保留 |
| 安全存储 | ESecureStorage | 使用随机测试账号，写入、读取并删除测试键 |
| 相机权限 | EPermissions | 仅读取当前授权状态，不申请访问 |
| 选择图片 | ESystemMediaPicker | 仅显示字节数，不上传。选择器可能生成临时缓存，Android 启动时检查中断恢复 |
| 登录资料 | joinDisplayName | 输入姓名或留空，查看合并结果，数据不上传 |

Web 可操作偏好设置、安全存储、选择图片和登录资料。安全存储需要本机回环地址或 HTTPS。网络、日志和数据库依赖原生套接字或文件系统，相机权限示例只在手机端开放。手机端采用系统图片选择器，无需全库授权。Android 编译 SDK 为 37，最低版本仍为 API 29。示例应用关闭自动备份，避免跨设备还原无法解密的安全存储数据。

## 测试

`foundations/flutter/examples/component_gallery/test/native_tools_test.dart` 使用真实本机回环、临时文件和数据库。`foundations/flutter/examples/component_gallery/test/device_tools_test.dart` 使用平台替身验证安全存储清理、权限状态、图片取消和中断恢复。工具入口、姓名处理与跨栏状态由 `foundations/flutter/examples/component_gallery/test/playground_test.dart` 覆盖。

foundations/flutter/examples/component_gallery/test/playground_test.dart 覆盖 375 × 812 逻辑像素下目录搜索、多选日历、五组组合示例进出、深色切换、行程编辑与跨栏保留。foundations/flutter/examples/component_gallery/test/starter_test.dart 验证应用骨架的跨页状态联动与系统返回。
