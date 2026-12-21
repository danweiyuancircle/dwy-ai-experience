"""SDK 密钥管理输出。"""

from datetime import datetime

from pydantic import BaseModel, Field


class ApiKeyResponse(BaseModel):
    """API Key 信息响应(列表页)。

    access_key 完整展示(公开标识),sign_secret 仅返回掩码(••••xxxx)。
    """

    uuid: str
    access_key: str
    sign_secret_masked: str = Field(description="Secret Key 掩码,如 ••••abcd")
    created_at: datetime
    last_used_at: datetime | None


class ApiKeyCreatedResponse(BaseModel):
    """API Key 创建/重置响应(仅创建/重置时一次性返回完整 sign_secret)。"""

    uuid: str
    access_key: str
    sign_secret: str = Field(repr=False, description="完整签名密钥,仅此一次返回,请立即保存")
    created_at: datetime


def mask_sign_secret(sign_secret: str) -> str:
    """生成 sign_secret 的展示掩码:前缀 + 后 4 位。"""
    if len(sign_secret) >= 4:
        return "••••" + sign_secret[-4:]
    return "••••"
