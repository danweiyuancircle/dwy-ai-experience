"""对同一个待发布 wheel 逐组创建干净环境，避免全量安装掩盖缺失依赖。"""

import subprocess
import sys
import tomllib
from pathlib import Path
from tempfile import TemporaryDirectory

BACKEND = Path(__file__).resolve().parents[1] / "foundations" / "backend-py"
IMPORTS = {
    "auth": "dwyeapi.auth.routes dwyeapi.auth_apple google.auth",
    "device": "dwyeapi.device",
    "storage": "dwyeapi.storage dwyeapi.downloads",
    "tasks": "dwyeapi.tasks.worker arq",
    "notify": "dwyeapi.notify.sqlalchemy apprise",
    "wechatpay": "dwyeapi.notify.wechatpay",
    "alipay": "dwyeapi.payment.gateways.alipay_precreate alipay",
    "payment": "dwyeapi.payment dwyeapi.payment.gateways.wechat_native",
    "email-resend": "resend",
    "email": "dwyeapi.providers.email resend",
    "email-notify": "dwyeapi.notify.email resend",
    "apple": "dwyeapi.notify.apple appstoreserverlibrary",
    "migrations": "dwyeapi.payment.migrations alembic",
}
SMOKE = {
    "payment": ["epayment/tests/wheel_smoke.py"],
    "wechatpay": ["ewechatpay-notify/tests/wheel_smoke.py"],
    "notify": ["eapple-notify/tests/base_wheel_smoke.py"],
    "email-notify": ["eemail-notify/tests/wheel_smoke.py"],
    "apple": [f"eapple-notify/tests/{case}_wheel_smoke.py"
              for case in ("apple", "ratings", "asc", "analytics")],
    "dev": ["eauth/tests/packaging_smoke.py", "enotify/tests/delivery_wheel_smoke.py"],
}
CHECK = """
import importlib, importlib.metadata as metadata, importlib.util, sys
import dwyeapi
assert dwyeapi.__version__ == sys.argv[1] == metadata.version('dwyeapi')
assert 'site-packages' in dwyeapi.__file__
assert not any(d.name.lower().startswith('dwy-') for d in metadata.distributions())
if not sys.argv[2:]:
    for sdk in ('boto3', 'arq', 'wechatpayv3', 'alipay', 'resend', 'appstoreserverlibrary', 'apprise'):
        assert importlib.util.find_spec(sdk) is None, sdk
for module in sys.argv[2:]:
    importlib.import_module(module)
"""


def main(wheel: Path) -> None:
    """只从本次构建的 wheel 和公开索引安装，不读取本机 workspace 源。"""
    project = tomllib.loads((BACKEND / "pyproject.toml").read_text())["project"]
    version = project["version"]
    assert set(project["optional-dependencies"]) == set(IMPORTS) | {"all", "dev"}
    groups = ["", *IMPORTS, "auth,payment", "payment,notify", "auth,storage",
              "auth,payment,notify,alipay,email-resend,storage", "all", "dev"]
    for group in groups:
        print("Checking", group or "core", flush=True)
        with TemporaryDirectory() as tmp:
            python = Path(tmp) / "venv/bin/python"
            subprocess.run(["uv", "venv", "--no-config", "-q", "--python", sys.executable, python.parents[1]],
                           check=True, cwd=tmp)
            requirement = str(wheel) + (f"[{group}]" if group else "")
            subprocess.run(["uv", "pip", "install", "--no-config", "--no-sources", "-q", "--python", python,
                            "--default-index", "https://pypi.org/simple", requirement], check=True, cwd=tmp)
            subprocess.run(["uv", "pip", "check", "--python", python], check=True, cwd=tmp)
            keys = IMPORTS if group in ("all", "dev") else group.split(",") if group else []
            modules = [module for key in keys for module in IMPORTS[key].split()]
            subprocess.run([python, "-I", "-c", CHECK, version, *modules], check=True, cwd=tmp)
            if group == "apple":
                # 仅离线持久化测试使用 SQLite，先验收纯 Apple 安装。
                subprocess.run(["uv", "pip", "install", "--no-config", "-q", "--python", python,
                                "--default-index", "https://pypi.org/simple", "aiosqlite==0.22.1"], check=True, cwd=tmp)
            for script in SMOKE.get(group, ()):
                subprocess.run([python, "-I", BACKEND / "packages" / script, version], check=True, cwd=tmp)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
