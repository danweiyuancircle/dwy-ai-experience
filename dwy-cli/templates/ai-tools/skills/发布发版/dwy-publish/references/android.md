# Android 发布流程

适用：Android 产物——**应用包（apk/aab→分发/商店）** 或 **SDK（aar→maven）**。

## 先判产物形态

- 应用包：有 application module、产出 apk/aab → 走 app 路径
- SDK：library module、产出 aar、有 maven publish 配置 → 走 SDK 路径

## 版本（通用步，固化）

- `versionName` = 语义版本号，按发布 skill 的版本决策规则确定。
- 新上传构建的 `versionCode` 遵循渠道及项目的递增要求。
- 多文件同步见 `version-sync.md`。

## build / publish（项目步，不写死命令）

命令来自缓存（build_cmd/publish_cmd），缓存缺则按 `publish-config.md` 探测：
- 探测线索：`build.gradle(.kts)` task、`gradlew`、`fastlane/`、CI workflow
- 探测不到→问用户→缓存

按缓存 method 分流：
- `maven` → 用项目实际的 maven 发布命令（gradle publish task / 私有源）
- `github-action` → 引 `../dwy-github-action-publish`（先过通用检查）
- `local` → 缓存的本地构建/发布命令

按用户授权和实际分发渠道判定正式交付。仅构建、签名或验证 Release APK 不等于生产发布，预览和联调渠道使用普通标签。

## changelog / tag / 安全检查 / 监控

- changelog → `changelog.md`（使用该工程既有路径和格式）
- tag → `git-tag.md`（每次 bump 必打；版本串与 changelog 标题一致）
- 按项目要求检查发布产物和敏感信息。
- 监控 + 结果 → `monitor-notify.md`
