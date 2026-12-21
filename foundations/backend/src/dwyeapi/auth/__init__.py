"""应用认证、会话与路由，业务数据由宿主提供。"""

from importlib import import_module

from .contracts import (
    AuthAdmission,
    AuthPrincipal,
    LoginIdentity,
    SessionBackend,
    SessionTokens,
    VerifiedIdentity,
)
from .email_auth import (
    AuthLimits,
    EEmailCodeSender,
    EmailAuthConfig,
    EmailCodeChallenge,
    EmailCodeSender,
    PasswordPolicy,
    SessionPolicy,
)
from .google import EOfficialGoogleVerifier
from .models import (
    AccountDeletion,
    AuthError,
    DevicePage,
    DeviceQuery,
    DeviceSummary,
    GoogleConfig,
    GoogleIdentity,
    GoogleVerifier,
    TokenResponse,
    UserProfile,
)
from .session_backend import EJWTSessionBackend
from .session_storage import SessionTables, register_session_tables
from .storage import AuthTables, build_auth_tables

# 兼容旧消费者的显式导入；import dwyeapi.auth 不隐式加载 EAPI/FastAPI。
_LAZY_EXPORTS = {
    "AuthBinding": (".routes", "AuthBinding"),
    "install_runtime_auth": (".routes", "install_runtime_auth"),
    "create_principal_dependency": (".routes", "create_principal_dependency"),
    "EAuthService": (".service", "EAuthService"),
    "install_auth_routes": (".http", "install_auth_routes"),
    "EAuthRuntime": (".runtime", "EAuthRuntime"),
    "RuntimeTables": (".runtime_storage", "RuntimeTables"),
    "build_runtime_tables": (".runtime_storage", "build_runtime_tables"),
    "SubjectAdapter": (".subjects", "SubjectAdapter"),
    "EmailSubjectAdapter": (".subjects", "EmailSubjectAdapter"),
    "SubjectRegistration": (".subjects", "SubjectRegistration"),
    "ExternalIdentity": (".providers", "ExternalIdentity"),
    "ExternalIdentityProvider": (".providers", "ExternalIdentityProvider"),
    "EGoogleIdentityProvider": (".providers", "EGoogleIdentityProvider"),
}


def __getattr__(name: str):
    """保留既有入口；新 runtime 使用独立合同，不依赖旧业务用户表。"""
    target = _LAZY_EXPORTS.get(name)
    if target is None:
        raise AttributeError(name)
    module, attribute = target
    value = getattr(import_module(module, __name__), attribute)
    globals()[name] = value
    return value


__all__ = [
    "AuthBinding",
    "install_runtime_auth",
    "create_principal_dependency",
    "AuthAdmission",
    "AuthPrincipal",
    "LoginIdentity",
    "EmailSubjectAdapter",
    "EAuthRuntime",
    "ExternalIdentity",
    "ExternalIdentityProvider",
    "EGoogleIdentityProvider",
    "EJWTSessionBackend",
    "RuntimeTables",
    "SessionBackend",
    "SessionTables",
    "SessionTokens",
    "SubjectAdapter",
    "SubjectRegistration",
    "VerifiedIdentity",
    "build_runtime_tables",
    "register_session_tables",
    "AccountDeletion",
    "AuthError",
    "AuthLimits",
    "EmailAuthConfig",
    "EEmailCodeSender",
    "EmailCodeSender",
    "EmailCodeChallenge",
    "PasswordPolicy",
    "SessionPolicy",
    "EAuthService",
    "AuthTables",
    "DevicePage",
    "DeviceQuery",
    "DeviceSummary",
    "GoogleConfig",
    "GoogleIdentity",
    "GoogleVerifier",
    "EOfficialGoogleVerifier",
    "TokenResponse",
    "UserProfile",
    "build_auth_tables",
    "install_auth_routes",
]
