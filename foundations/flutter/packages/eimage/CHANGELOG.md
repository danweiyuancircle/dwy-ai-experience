# Changelog

## 0.3.0 - 2026-12-19

- 新工作区保留 EImage、EImageSource 与 EImageCache 调用方式。默认加载指示和重试切换到 liquid_glass_widgets。
- 网络图片使用 Flutter ImageProvider 和 flutter_cache_manager。调用方不应再依赖 provider 的具体实现类型。缓存过期时等待更新流结束后解码最后一份数据。
- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Flutter/dwy-flutter-appkit/references/design-images.md 的图片接入说明，公开来源、账号隔离和清理顺序不变。
