# 源码与公开包分发

GitHub 源码仓库 `https://github.com/danweiyuancircle/dwy-ai-experience` 公开。npm/PyPI 安装包公开发布，允许任何人下载使用，无需 GitHub 仓库权限。公开包包含运行所需实现与资源；仓库可见性与安装包可见性分开管理。

## 发布入口

| 包 | 目录 | 标签 | GitHub Actions |
| --- | --- | --- | --- |
| `@dwydev/eui` | `frontend/eui/` | `@dwydev/eui@VERSION` | `.github/workflows/publish-eui.yml` |
| `@dwydev/ekit` | `frontend/ekit/` | `@dwydev/ekit@VERSION` | `.github/workflows/publish-ekit.yml` |
| `@dwydev/eadmin` | `frontend/eadmin/` | `@dwydev/eadmin@VERSION` | `.github/workflows/publish-eadmin.yml` |
| `@dwydev/eauth` | `frontend/eauth/` | `@dwydev/eauth@VERSION` | `.github/workflows/publish-eauth.yml` |
| `@dwydev/epayment` | `frontend/epayment/` | `@dwydev/epayment@VERSION` | `.github/workflows/publish-epayment.yml` |
| `create-dwy` | `dwy-cli/` | `create-dwy@VERSION` | `.github/workflows/publish-cli.yml` |
| `dwyeapi` | `backend/` | `dwyeapi@VERSION` | `.github/workflows/publish-eapi.yml` |

`VERSION` 必须与对应包元数据一致。正常分支推送只验证代码，不发布 registry 包。修改后需要发布新版本，不能覆盖已经存在的 npm/PyPI 版本，也不重打已交付标签。

所有发布都走 GitHub Actions + OIDC，不使用长期 npm/PyPI token；发布前使用 `scripts/private_release.py check` 验证仓库访问；公开或私有状态均可通过，访问失败或响应无效时中止。

本仓库所有 PyPI 包都不运行 Windows 发布或测试任务。Python 发布任务使用 Linux runner；设备指纹的原生验收额外覆盖 macOS Intel 与 Apple Silicon。统一发布 dwyeapi wheel 和源码包。Apple 客户端的原生库继续通过 SwiftPM 分发。

每个 npm 包需要先完成包初始化，再在 npm 后台配置 Trusted Publisher，绑定本仓库及对应工作流文件；新增 npm 包不能只添加工作流就假设首发授权已经可用。PyPI 项目同样需要配置可信发布者，新项目可配置 Pending Publisher。这些后台绑定需在实际发版前核对，源码配置不能代替后台授权；不以长期发布 token 绕过这些前提。

后端统一由 publish-eapi.yml 使用 GitHub Actions OIDC 发布，只推送 dwyeapi@版本 标签。先验证核心、独立 Extras、业务组合、全部 Extras 及实际发布包，再上传。旧包历史版本保留。前端先满足 EUI/EKIT 的依赖版本，再发布管理端与网页认证包。

每个 Python 发布工作流在上传前执行 `scripts/check_python_distribution.py`：检查 wheel 命名空间、归档敏感文件和直接源依赖，再在仓库外创建临时环境，从官方 PyPI 解析依赖并安装本轮实际 wheel，使用隔离 Python 验证版本和导入路径。源码测试通过但公开依赖缺失时，发布会在上传前失败。

npm 发布继续使用 Trusted Publishing；不添加强制 provenance 参数。公开 npm 包不设置 `private: true`，scoped 包使用 `publishConfig.access: public`；根工作区仍保留 `private: true`。Python 包不使用禁止上传的 Private classifier。

## 安装与更新

模块选择与迁移见[统一发行说明](../backend/docs/unified.md)。

```bash
pnpm add @dwydev/eui @dwydev/ekit @dwydev/eadmin @dwydev/eauth
npm install --global create-dwy
dwy upgrade
python -m pip install 'dwyeapi[auth,device,notify,apple,email-notify]==0.16.0'
```

`dwy` 默认使用安装包内的 `templates/ai-tools/`，不克隆源码仓库。开发者可显式使用 `DWY_TEMPLATE_SOURCE_DIR` 指向本地模板目录；不存在的显式目录会报错。

本地 Web 验证使用 `.node-version` 指定的 Node 22.14.0。本机若使用 Node 26，其原生 Web Storage 可能干扰 Vitest/jsdom，可局部设置 `NODE_OPTIONS=--no-experimental-webstorage` 运行测试。

## SwiftPM 与 GitHub 快照

Apple 消费者继续通过 Xcode/SwiftPM 访问同一公开 Git 仓库，使用标准语义化版本标签。公开 npm/PyPI 发布不会改变 SwiftPM 的访问方式。

`.github/workflows/private-release.yml` 保留跨包 Web/Python/Swift 验证，并可在语义化标签下生成 GitHub Release 快照。快照使用短期 `GITHUB_TOKEN`，包含实际构建产物、`release-manifest.json` 和 `SHA256SUMS`，是补充交付渠道。

历史 `0.4.1` GitHub Release 及其原始哈希清单保留，不能把后续同版本重建产物冒充该历史发布。需要下载历史快照时，可使用 `scripts/private_release.py download`，命令会验证产物大小和哈希；日常 Node/Python 消费直接使用公开 registry。

## 验证边界

本地构建、单测、YAML 检查和安装包 smoke 不代表 npm/PyPI 已经发布成功。正式发布还需核对可信发布者绑定，运行标签工作流，并从公共 registry 安装新版本验收。

真实 Google OAuth、Apple 购买及业务后端部署分别验收，不由基础包发布测试代替。
