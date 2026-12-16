# 前端部署流程

适用：站点、SPA、SSR、前端容器镜像或线上前端环境。

## 版本（通用步，固化）

- 按发布 skill 的版本决策规则确定版本；多文件同步见 `version-sync.md`（前端改 `package.json` 的 `version`）。
- 执行入口的发布检查。已记录的版本和日期保持不变，按 `git-tag.md` 单独核对目标环境的标签。仅缺正式标签时在原提交补标。

## build / deploy（项目步，不写死命令）

命令来自缓存（build_cmd/publish_cmd），缓存缺则按 `publish-config.md` 探测：
- 探测线索：`package.json` scripts（build/deploy）、`vite.config.*`、`Dockerfile`、`Makefile`、CI workflow
- 探测不到→问用户→缓存

按缓存 method 分流：
- `github-action` → 引 `../dwy-github-action-publish`（CI 推荐 OIDC，先过通用检查）
- `local` → 缓存的本地构建/部署命令（推镜像 / 传 CDN·OSS / 部署脚本）

## changelog / tag / 监控

- changelog → `changelog.md`（使用该工程既有路径和格式）
- tag → `git-tag.md`（每次 bump 必打；版本串与 changelog 标题一致）
- 监控 + verify → `monitor-notify.md`（前端信号：页面访问 / 版本接口 / 产物 hash / CDN 刷新）
