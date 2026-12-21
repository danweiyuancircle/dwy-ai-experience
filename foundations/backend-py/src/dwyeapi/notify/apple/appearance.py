"""Apple 通知的应用名称与场景展示。"""

from typing import Annotated

from dwyeapi.notify import NotificationAppearance
from pydantic import BeforeValidator, Field

from .validation import validate_apple_app_name

NotificationAppName = Annotated[str, BeforeValidator(validate_apple_app_name), Field(max_length=60)]


def app_appearance(appearance: NotificationAppearance, app_name: str) -> NotificationAppearance:
    """将应用名称加到发送者前缀，保留场景和头像，兼容已有较长的应用名。"""
    label = appearance.username
    name = "".join(" " if ord(char) < 32 or ord(char) == 127 else char for char in app_name).strip()
    limit = 80 - len(label) - 1 if label else 80
    if not name or limit < 1:
        return appearance
    prefix = name[:limit].rstrip()
    return appearance.model_copy(update={"username": f"{prefix} {label}" if label else prefix})
