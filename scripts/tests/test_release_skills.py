"""使用真实提交、标签和 pre-push 输入检查发版。"""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


CHECK = Path(__file__).resolve().parents[1] / "check_release_skills.py"
GENERIC = CHECK.parents[1] / "tools/dwy-cli/templates/ai-tools/skills/发布发版/dwy-share-release/scripts/release.py"
SKILLS = "tools/dwy-cli/templates/ai-tools/skills/"
KIT = SKILLS + "Apple/dwy-apple-appkit/SKILL.md"
LOG = "foundations/apple/CHANGELOG.md"


class ReleaseSkills(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.git("init", "-q", "-b", "develop")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.org")
        self.write(KIT, "旧接口")
        self.write(SKILLS + "Apple/dwy-macos/SKILL.md", "平台指南")
        self.write(SKILLS + "Vue/dwy-vue-appkit/SKILL.md", "组件指南")
        self.write(LOG, "## 1.0.0\n")
        self.base = self.commit()
        self.git("tag", "1.0.0")

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root, text=True).strip()

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-qm", "fixture")
        return self.git("rev-parse", "HEAD")

    def check(self, arg, success, stdin=""):
        result = subprocess.run([sys.executable, str(CHECK), arg], cwd=self.root,
                                text=True, input=stdin, capture_output=True)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode == 0, success, output)
        return output

    def test_tag_checks_committed_content_and_platform(self):
        self.write("foundations/apple/Sources/macOS/Export.swift", "public struct EExport {}")
        self.write(LOG, f"## 1.1.0\nSkill 同步检查：已更新 {KIT}\n")
        bad = self.commit()
        self.write(KIT, "EExport")
        self.assertIn("dwy-apple-appkit", self.check("1.1.0", False))
        self.commit()
        self.assertIn("dwy-macos", self.check("1.1.0", False))
        self.write(LOG, f"## 1.1.0\nSkill 同步检查：已更新 {KIT}\n"
                        "Skill 同步检查：dwy-macos 无需更新，平台指南没有导出接口示例\n")
        self.commit()
        self.check("1.1.0", True)
        self.assertIn("dwy-apple-appkit", self.check("--pre-push", False,
                      f"HEAD {bad} refs/tags/1.1.0 {'0'*40}\n"))

    def test_shared_requires_both_platforms_and_swift(self):
        self.write("foundations/apple/Sources/Shared/Core.swift", "internal struct Core {}")
        self.write(LOG, "## 1.1.0\nSkill 同步检查：dwy-apple-appkit 无需更新，仅调整私有实现\n")
        head = self.commit()
        output = self.check("--pre-push", False, f"HEAD {head} refs/heads/develop {self.base}\n")
        for name in ("dwy-macos", "dwy-ios", "dwy-swift"):
            self.assertIn(name, output)

    def test_first_release_requires_current_section_and_reason(self):
        self.write("foundations/web/eui/package.json", '{"name":"@dwydev/eui","version":"1.0.0"}')
        log = "foundations/web/eui/CHANGELOG.md"
        self.write(log, "## 1.0.0\nSkill 同步检查：dwy-vue-appkit 无需更新\n"
                        "## 0.9.0\nSkill 同步检查：dwy-vue-appkit 无需更新，仅修复内部实现\n")
        self.commit()
        self.assertIn("dwy-vue-appkit", self.check("@dwydev/eui@1.0.0", False))
        path = SKILLS + "Vue/dwy-vue-appkit/references/ui.md"
        self.write(path, "新组件")
        self.write(log, f"## 1.0.0\nSkill 同步检查：已更新 {path}\n")
        self.commit()
        self.check("@dwydev/eui@1.0.0", True)
        self.check("@dwydev/eui@1.0.1", False)

    def test_flutter_version_and_ordinary_push(self):
        self.write("foundations/flutter/packages/elog/pubspec.yaml", "name: dwy_log\nversion: 0.2.0\n")
        head = self.commit()
        self.assertIn("foundations/flutter/packages/elog", self.check("--pre-push", False,
                      f"HEAD {head} refs/heads/develop {self.base}\n"))
        self.write("foundations/flutter/packages/elog/lib/log.dart", "class ELog {}")
        new = self.commit()
        self.check("--pre-push", True, f"HEAD {new} refs/heads/develop {head}\n")

    def test_workspace_move_with_same_version_is_not_a_release(self):
        self.write("frontend/eui-react/package.json", '{"version":"1.0.0"}')
        self.write("frontend/eui-react/CHANGELOG.md", "## 1.0.0\n")
        old = self.commit()
        (self.root / "foundations/web").mkdir(parents=True)
        self.git("mv", "frontend/eui-react", "foundations/web/eui-react")
        new = self.commit()
        self.check("--pre-push", True, f"HEAD {new} refs/heads/develop {old}\n")

    def test_ios_template_and_annotated_tag(self):
        self.write("foundations/apple/Templates/ios-app/Main.swift", "public struct EMain {}")
        self.write(LOG, "## 1.1.0\nSkill 同步检查：dwy-apple-appkit 无需更新，仅调整模板入口\n")
        self.commit()
        self.git("tag", "-a", "1.1.0", "-m", "release")
        tag = self.git("rev-parse", "1.1.0")
        self.assertIn("dwy-ios", self.check("--pre-push", False,
                      f"refs/tags/1.1.0 {tag} refs/tags/1.1.0 {'0'*40}\n"))

    def test_python_and_react(self):
        for root, name, skill in (("foundations/backend-py", "dwyeapi", "python"),
                                  ("foundations/backend-py/packages/ewebhooks", "dwy-webhooks", "python"),
                                  ("foundations/web/eui-react", "@dwydev/eui-react", "react")):
            with self.subTest(name=name):
                if skill == "react":
                    self.write(root + "/package.json", '{"version":"1.0.0"}')
                else:
                    self.write(root + "/pyproject.toml", '[project]\nversion = "1.0.0"')
                self.write(root + "/CHANGELOG.md", "## 1.0.0\n")
                self.commit()
                self.assertIn(f"dwy-{skill}-appkit", self.check(name + "@1.0.0", False))

    def test_go_backend_release(self):
        log = "foundations/backend-go/CHANGELOG.md"
        go_skill = SKILLS + "Go/dwy-go-appkit/SKILL.md"
        self.write(log, "## 0.1.0 - 2026-12-21\n")
        self.commit()
        self.assertIn("dwy-go-appkit", self.check("foundations/backend-go/v0.1.0", False))
        self.write(go_skill, "---\nname: dwy-go-appkit\n---\n")
        self.write(log, f"## 0.1.0 - 2026-12-21\n- Skill 同步检查：已更新 {go_skill}\n")
        self.commit()
        self.check("foundations/backend-go/v0.1.0", True)
        self.check("foundations/backend-go/v0.1.1", False)

    def test_real_push_rejects_missing_record(self):
        remote = self.root / ".git" / "remote.git"
        self.git("init", "--bare", str(remote))
        self.git("config", "core.hooksPath", ".git/hooks")
        (self.root / ".git/hooks/pre-push").symlink_to(CHECK.with_name("pre-push"))
        (self.root / "scripts").symlink_to(CHECK.parent)
        self.git("push", str(remote), "HEAD:refs/heads/develop")
        self.write(LOG, "## 1.1.0\n")
        self.commit()
        push = subprocess.run(["git", "push", str(remote), "HEAD:refs/heads/develop"],
                              cwd=self.root, text=True, capture_output=True)
        self.assertNotEqual(push.returncode, 0)
        self.assertIn("dwy-apple-appkit", push.stderr)
        self.assertEqual(self.git("ls-remote", str(remote), "develop").split()[0], self.base)

    def test_latest_stable_change_cannot_count_again(self):
        self.git("tag", "1.1.0-beta.1")
        self.write(KIT, "正式版旧内容")
        self.commit()
        self.git("tag", "1.1.0")
        self.write(LOG, f"## 1.2.0\nSkill 同步检查：已更新 {KIT}\n")
        self.commit()
        self.assertIn("dwy-apple-appkit", self.check("1.2.0", False))
        self.write(KIT, "新版本")
        self.write(LOG, f"## 1.2.0\nSkill 同步检查：已更新 {KIT}.bak\n")
        self.commit()
        self.check("1.2.0", False)

    def test_deleted_skill_cannot_be_waived(self):
        (self.root / KIT).unlink()
        self.write(LOG, "## 1.1.0\nSkill 同步检查：dwy-apple-appkit 无需更新，仅调整内部实现\n")
        self.commit()
        self.assertIn("dwy-apple-appkit", self.check("1.1.0", False))

    def test_other_library_hook(self):
        self.git("config", "core.hooksPath", ".git/hooks")
        hook = self.root / ".git/hooks/pre-push"
        install = [sys.executable, str(GENERIC), "--install"]
        ordinary = subprocess.run(install, cwd=self.root, capture_output=True, text=True)
        self.assertIn("release-skills.json", ordinary.stderr)
        self.assertFalse(hook.exists())
        self.write("release-skills.json", json.dumps({"branch": "main", "packages": {
            "core@": {"manifest": "库/package.json", "changelog": "CHANGELOG.md", "skills": ["skills/通用/core-guide"]}
        }}))
        self.write("库/package.json", '{"version":"1.0.0"}')
        self.write("CHANGELOG.md", "## 1.0.0\n")
        self.write("skills/通用/core-guide/SKILL.md", "旧指南")
        old = self.commit()
        self.git("tag", "core@1.0.0")
        self.git("branch", "main")
        subprocess.run(install, cwd=self.root, check=True)
        self.assertTrue(hook.exists())
        self.write("库/package.json", '{"version":"1.1.0"}')
        self.write("CHANGELOG.md", "## 1.1.0\nSkill 同步检查：已更新 skills/通用/core-guide/SKILL.md\n")
        bad = self.commit()
        self.write("skills/通用/core-guide/SKILL.md", "新指南")
        good = self.commit()
        self.git("switch", "-q", "-c", "archive", self.base)
        for ref, dest, valid in [(self.base, "heads/archive", True), (self.base, "tags/other@1.0.0", True),
                                 (self.base, "tags/core@1.1.0", False),
                                 (bad, "heads/main", False), (bad, "tags/core@1.1.0", False),
                                 (bad, "tags/other@1.1.0", True), (good, "tags/core@1.1.0", True)]:
            result = subprocess.run([hook], cwd=self.root, input=f"HEAD {ref} refs/{dest} {old}\n",
                                    text=True, capture_output=True)
            with self.subTest(ref=ref, dest=dest):
                self.assertEqual(result.returncode == 0, valid, result.stderr)
        hook.write_text("#!/bin/sh\nexit 1\n")
        self.assertNotEqual(subprocess.run(install, cwd=self.root, capture_output=True).returncode, 0)
        self.assertEqual(hook.read_text(), "#!/bin/sh\nexit 1\n")
