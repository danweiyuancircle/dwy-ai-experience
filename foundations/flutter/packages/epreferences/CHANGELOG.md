# Changelog

## 0.2.0 - 2026-12-06

- 自有组件和工具类统一使用 E 前缀，调用方须更新类型引用。
- 首次通过 dwy_preferences@0.2.0 分发。通过 EPreferences 读写，使用 DwyPreferenceKey 声明类型化键。
- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-flutter-appkit/SKILL.md 的 Git 标签接入方式。偏好作用域和初始化要求不变。

## 0.1.0

- 新增基于 SharedPreferencesAsync 的 typed key 与产品作用域隔离。
- 新增范围清理和插件失败传播测试。
- 源码首版，尚未通过 SDK 或双端验收。
