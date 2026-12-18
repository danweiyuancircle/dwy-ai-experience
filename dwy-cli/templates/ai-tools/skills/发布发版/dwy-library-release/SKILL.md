---
name: dwy-library-release
description: 修改、审查或发布自有基础库、组件库、SDK 和可复用包时，核对接入 Skill，配置 Git pre-push 并检查发布提交。适用于各基础库源仓库。仅消费、升级依赖或发布普通应用时不触发。
---

# 基础库与接入指南同步

先确认当前项目拥有待发布的库。按仓库指令使用 dwy-dev、dwy-git 和 dwy-publish。普通改动只检查受影响的指南和示例，不自动升版、打标签或推送。

## 识别项目

- 优先复用仓库已有检查器和 Hook。dwy-shared 使用仓库根的 `scripts/check_release_skills.py`、`scripts/pre-push` 和 `docs/release-skills.md`，无需创建第二份配置。
- 其他基础库查看根目录的 `release-skills.json`。未配置时，核实真实主干、发行单元、标签、版本文件、Changelog 和维护的接入 Skill。按下例创建仓库配置，随项目提交。不能从消费项目反推库的发布权限。
- 下文 `$CHECK` 代表本 Skill 自带的 [scripts/release.py](scripts/release.py) 的绝对路径。在目标仓库根使用 Python 3.11+，无需安装包。Hook 依赖该脚本路径，跨机器需各自安装。CI 使用相同版本的脚本并检出完整历史与标签。

```json
{
  "branch": "main",
  "packages": {
    "core@": {
      "manifest": "package.json",
      "changelog": "CHANGELOG.md",
      "skills": ["skills/core-guide"]
    }
  }
}
```

packages 的键为真实标签前缀，如 `core@`、`v`，纯语义化标签用空字符串。独立发布的包逐项配置，同一包的子入口共用一项。manifest 支持 package.json、pyproject.toml、pubspec.yaml。省略时读取 Changelog 最新的 `## 1.2.3 - 日期`。skills 是同一仓库内必检 Skill 的目录数组，全部路径相对仓库根。跨仓指南须另行核对来源提交，不得用虚假本地记录替代。

## 安装与验证

dwy-shared 按仓库的 `docs/release-skills.md` 安装专用入口，下面的 `--install` 仅用于采用 JSON 配置的其他库。

在配置提交到本地主干后执行 `python3 "$CHECK" --install`，仅安装当前仓库的 Git pre-push。重复安装同一脚本可以安全执行。若已有其他钩子，保留原检查，按项目机制串联 `python3 "$CHECK" --pre-push refs/heads/main`（替换为实际主干），两项各自读取完整的 Git 标准输入，任一失败就阻止推送。不要改全局 core.hooksPath。未经配置的应用不安装。

## 发布顺序

1. 获取完整标签，比较上个同包标签与拟发布提交，并检查工作区遗漏。首次发布审阅全部公开入口。核对新增、删除、改名、签名和默认值变化，以及权限、生命周期、配置、依赖、迁移和可运行示例。同步受影响的 Skill 正文和引用，删除失效用法。
2. 在本版 Changelog 下逐项写明依据。例如 `Skill 同步检查：已更新 skills/core-guide/SKILL.md` 或 `Skill 同步检查：core-guide 无需更新，仅调整内部缓存淘汰顺序`。无变更的指南不强改。脚本不能验证文字是否真实覆盖行为。
3. 获得授权后提交实现、测试、记录和指南。打标签前执行 `python3 "$CHECK" 'core@1.2.3'`，按实际标签替换示例。检查读取 HEAD，推送钩子读取待推送对象。提交变化后重新检查。
4. 按授权先推主干并核对远端 SHA。使用 dwy 管理模板的项目执行 `dwy refresh`，核对模板来源、全局共享副本和已启用入口与提交一致。仅修改模板的交付也执行刷新。其他项目用其实际的指南分发方式验收，不把无关模板刷新当成成功。
5. 检查、推送或同步失败时停止后续发布。只有已获发布授权才能打标签并推送。按仓库要求核对发布物和标签。Git 本地 Hook 可被绕过，生产发布工作流应在上传之前再次执行检查。
