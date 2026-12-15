"""不同应用的限流、会话和邮件设置不共享可变状态。"""

import pytest
from pydantic import BaseModel, ValidationError

from dwyeapi.auth import AuthLimits, EmailAuthConfig, PasswordPolicy, SessionPolicy
from dwyeapi.auth.models import AuthError


def test_policy_boundaries():
    class Settings(BaseModel):
        email: EmailAuthConfig
        limits: AuthLimits
        session: SessionPolicy

    secret = "isolated-example" * 3
    app = Settings(
        email={"challenge_secret": secret}, limits={"login_ip": 3}, session={"rolling_refresh": True}
    )
    assert secret not in app.model_dump_json()
    assert app.limits.login_ip == 3
    assert AuthLimits().login_ip == 100
    assert not SessionPolicy().rolling_refresh
    with pytest.raises(ValidationError):
        AuthLimits(login_ip=0)
    with pytest.raises(ValidationError):
        EmailAuthConfig(challenge_secret=secret, login_ip=10)
    with pytest.raises(ValidationError):
        app.limits.login_ip = 4


def test_application_password_policy():
    relaxed = PasswordPolicy(min_length=8, min_classes=3)
    assert relaxed.validate_password("A123456!", new=True) == "A123456!"
    assert relaxed.validate_password("old", new=False) == "old"
    with pytest.raises(AuthError):
        relaxed.validate_password("12345678", new=True)
    with pytest.raises(AuthError):
        PasswordPolicy().validate_password("A123456!", new=True)
    with pytest.raises(AuthError):
        relaxed.validate_password("A1!" + "字" * 24, new=True)
