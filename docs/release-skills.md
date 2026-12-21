# 基础库发布前的 Skill 同步

独立 Skill [dwy-share-release](../tools/dwy-cli/templates/ai-tools/skills/发布发版/dwy-share-release/SKILL.md) 提供跨仓库检查和 Git 钩子安装。本仓库直接复用其中的检查器，保留已有的包映射和钩子入口。其他库按各自主干、包和标签配置，不继承本仓库的目录结构。

在仓库根目录使用 Python 3.11 或更高版本。首次配置先运行 `git fetch origin --tags`，用 `git rev-parse --git-path hooks/pre-push` 确认钩子位置。默认目录且没有现有 pre-push 时运行 `ln -s ../../scripts/pre-push .git/hooks/pre-push`。自定义目录使用指向本仓库脚本的绝对软链接。已有钩子需保留，并让两项检查各自读取完整的标准输入，任一失败即退出。

| 发布范围 | 拟发标签或版本来源 | 必检 Skill |
| --- | --- | --- |
| AppleAppKit | 语义化标签和 foundations/apple/CHANGELOG.md | dwy-apple-appkit，macOS、iOS 源码和应用模板分别追加 dwy-macos、dwy-ios，共享源码、公共模板或 Package.swift 追加双端及 dwy-swift |
| Vue 含 kit、管理后台等子入口 | @dwydev/eui@版本 | dwy-vue-appkit |
| React | @dwydev/eui-react@版本 | dwy-react-appkit |
| Python 含 extras | dwyeapi@版本 | dwy-python-appkit |
| 独立 Webhooks | dwy-webhooks@版本 | dwy-python-appkit |
| Go | foundations/backend-go/v版本 和 foundations/backend-go/CHANGELOG.md | dwy-go-appkit |
| Flutter | foundations/flutter/packages 各 pubspec.yaml 的 name@版本 | dwy-flutter-appkit，保持 publish_to: none |

1. 先核对同包上一可达标签以来的公开接口、默认行为、权限、初始化、依赖和迁移说明。首次发版检查完整接入说明。Flutter 无标签时，推送 develop 比较远端原提交。逐个核对 Skill 正文、引用和示例，移除失效用法。
2. 在对应 CHANGELOG.md 顶部本版的 `## 版本 - 日期` 下为每个必检 Skill 写一行。例如 macOS 单端修改可写以下两行。

   - Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-apple-appkit/references/ui.md`
   - Skill 同步检查：dwy-macos 无需更新，平台指南未包含本次变更的导出接口。

3. 提交后执行 `python3 scripts/check_release_skills.py '0.42.0'`（替换为实际拟发标签）。脚本读取 HEAD，检查版本、本版记录和已变更且仍存在的 Markdown 路径。脚本不能判断理由或文档语义是否正确，按 dwy-share-release 进行语义审查。
4. 获授权后单独推送 develop，核对远端 SHA，再在仓库根执行 `dwy refresh`。逐一核对本次模板的全局共享副本和已启用入口。使用本地模板源时留意未提交内容。失败时停止后续发布，普通模板交付也执行此刷新步骤。
5. 只有获得发版授权后才创建和推送标签。pre-push 检查 develop 版本变化和实际推送的标签对象。普通开发提交不要求提前写发版记录。npm 和 PyPI 工作流在发布前再次检查。Apple 在本机验证，本地钩子无法阻止其他未配置的客户端直接创建标签。
