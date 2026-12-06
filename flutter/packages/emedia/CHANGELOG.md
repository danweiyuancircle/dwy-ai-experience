# Changelog

## 0.2.0 - 2026-12-06

- 自有组件和工具类统一使用 E 前缀，调用方须更新类型引用。

- 增加无自定义 UI 的相册分页、缩略图、limited 授权和资源读取服务。
- 基于已批准的 photo_manager 3.12.0 与 image_picker 1.2.4，增加系统媒体选择、拍照和 Android lost data 恢复。
- 使用 DWY 模型和 session-scoped 文件读取接口，保留取消和错误语义。
- 添加 fake adapter 单元测试源码与平台配置说明；分析、测试和真机验收待 SDK 环境就绪。
