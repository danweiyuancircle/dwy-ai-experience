# Changelog

## Unreleased

- 增加 `ETabBar` 和 `ETabBarItem`，业务只通过 `dwy_design` 使用受控底部玻璃导航，不再直接依赖 `liquid_glass_widgets`。

## 0.3.0 - 2026-12-19

- 原工作区玻璃 UI 重构。EApp 负责初始化后的宿主装配，E 系列复用 liquid_glass_widgets 1.31.0 默认主题。加入独立分栏导航、输入和选择、列表、分页以及反馈控件。
- 破坏性变更：移除独立 Cupertino UI 重导出、旧主题令牌和兼容桥。详见 foundations/flutter/README.md。
- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-flutter-appkit/SKILL.md、tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-flutter-appkit/references/design-images.md 及 tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-foundations/flutter/ 内相关 UI 规范。
