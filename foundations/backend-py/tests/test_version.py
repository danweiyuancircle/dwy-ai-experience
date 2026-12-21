"""发布前从源码核对公开版本，避免等到安装包验证才发现漏改。"""

import tomllib
from pathlib import Path

import dwyeapi


def test_version_matches_manifest():
    manifest = Path(__file__).resolve().parents[1] / "pyproject.toml"
    assert dwyeapi.__version__ == tomllib.loads(manifest.read_text())["project"]["version"]
