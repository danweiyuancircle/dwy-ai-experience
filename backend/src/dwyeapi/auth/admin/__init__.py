"""管理员 Cookie 认证入口，与 Google 用户会话独立。"""

from .config import AdminAuthConfig
from .http import AdminAuthBinding, install_admin_auth
from .service import COOKIE_NAME, AdminSession, EAdminAuth

__all__ = [
    "COOKIE_NAME",
    "EAdminAuth",
    "AdminAuthBinding",
    "AdminAuthConfig",
    "AdminSession",
    "install_admin_auth",
]
