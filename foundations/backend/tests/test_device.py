"""设备实现随 wheel 分发，默认导入不得采集或加载设备信息。"""

import subprocess
import sys


def test_device_is_lazy():
    script = """
import sys
import dwyeapi
assert "dwyeapi.device" not in sys.modules
from dwyeapi.device import collect_device
assert callable(collect_device)
assert "dwy_device" not in sys.modules
"""
    subprocess.run([sys.executable, "-I", "-c", script], check=True)


def test_device_preserves_unrelated_import_failure():
    """核心内部导入错误不能被伪装成缺少设备 extra。"""
    script = """
import importlib.abc
import sys

class BrokenDevice(importlib.abc.MetaPathFinder):
    def find_spec(self, fullname, path=None, target=None):
        if fullname == "dwyeapi.device.collector":
            raise ModuleNotFoundError("broken internal import", name="broken_internal")

sys.meta_path.insert(0, BrokenDevice())
try:
    import dwyeapi.device
except ModuleNotFoundError as error:
    assert error.name == "broken_internal"
    assert "dwyeapi[device]" not in str(error)
else:
    raise AssertionError("internal import error must propagate")
"""
    result = subprocess.run([sys.executable, "-c", script], capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stderr
