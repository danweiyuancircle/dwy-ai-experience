# Changelog

## 0.2.0 - 2026-12-06

- 自有组件和工具类统一使用 E 前缀，调用方须更新类型引用。

## 0.1.0

- 新增 `DwyPermissions` 与 `DwyPermissionAdapter`。默认实现基于
  `permission_handler` 13.0.2，只覆盖 iOS 与 Android。
- 状态查询不弹系统框；永久拒绝只作为请求结果暴露。
