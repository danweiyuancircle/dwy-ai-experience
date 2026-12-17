"""SDK 自助密钥管理和签名校验由宿主分别挂载。"""

from collections.abc import Awaitable, Callable
from datetime import timedelta
from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, Request, Response, status
from redis.asyncio import Redis
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi import ApiResponse, dt
from dwyeapi.cache import incr_with_ttl
from dwyeapi.exceptions import AuthenticationError

from .models import ApiKey, ApiKeyConfig
from .schemas import ApiKeyCreatedResponse, ApiKeyResponse, mask_sign_secret
from .service import ApiKeyService
from .signing import ip_in_whitelist, nonce_window_seconds, normalize_query, verify_signature

__all__ = ["ApiKey", "ApiKeyConfig", "create_key_router", "create_sdk_dependency"]


def _to_list_response(api_key: ApiKey) -> ApiKeyResponse:
    """ORM 转列表响应(sign_secret 掩码处理)。"""
    return ApiKeyResponse(
        uuid=api_key.uuid,
        access_key=api_key.access_key,
        sign_secret_masked=mask_sign_secret(api_key.sign_secret),
        created_at=api_key.created_at,
        last_used_at=api_key.last_used_at,
    )


def _to_created_response(api_key: ApiKey) -> ApiKeyCreatedResponse:
    """ORM 转创建/重置响应(含完整 sign_secret)。"""
    return ApiKeyCreatedResponse(
        uuid=api_key.uuid,
        access_key=api_key.access_key,
        sign_secret=api_key.sign_secret,
        created_at=api_key.created_at,
    )


def create_key_router(*, get_db: Callable, require_owner_id: Callable, config: ApiKeyConfig) -> APIRouter:
    """挂载到独立前缀,require_owner_id 必须通过登录鉴权并返回当前用户 ID。"""

    def no_store(response: Response) -> None:
        response.headers["Cache-Control"] = "private, no-store"

    router = APIRouter(tags=["api-keys"], dependencies=[Depends(no_store)])

    @router.get("", response_model=ApiResponse[ApiKeyResponse | None], summary="查看 API Key")
    async def get_key(
        db: Annotated[AsyncSession, Depends(get_db)],
        owner: Annotated[int, Depends(require_owner_id)],
    ) -> ApiResponse[ApiKeyResponse | None]:
        """查看当前用户的 sdk API Key(sign_secret 仅返回掩码)。未创建时 data 为 null。"""
        service = ApiKeyService(db)
        key = await service.get_key(owner, config.client)
        if not key:
            return ApiResponse.ok(None)
        return ApiResponse.ok(_to_list_response(key))

    @router.post(
        "",
        status_code=status.HTTP_201_CREATED,
        response_model=ApiResponse[ApiKeyCreatedResponse],
        summary="创建 API Key",
    )
    async def create_key(
        db: Annotated[AsyncSession, Depends(get_db)],
        owner: Annotated[int, Depends(require_owner_id)],
    ) -> ApiResponse[ApiKeyCreatedResponse]:
        """创建 sdk API Key(每用户 sdk 最多 1 行)。仅此次返回完整 sign_secret。"""
        service = ApiKeyService(db)
        api_key = await service.create_key(owner, config.client)
        return ApiResponse.ok(_to_created_response(api_key))

    @router.post("/reset", response_model=ApiResponse[ApiKeyCreatedResponse], summary="重置 API Key")
    async def reset_key(
        db: Annotated[AsyncSession, Depends(get_db)],
        owner: Annotated[int, Depends(require_owner_id)],
    ) -> ApiResponse[ApiKeyCreatedResponse]:
        """重置 sdk API Key(原地轮换)。仅此次返回完整 sign_secret。不动 desktop。"""
        service = ApiKeyService(db)
        api_key = await service.reset_key(owner, config.client)
        return ApiResponse.ok(_to_created_response(api_key))

    @router.delete("", status_code=204)
    async def revoke(
        db: Annotated[AsyncSession, Depends(get_db)], owner: Annotated[int, Depends(require_owner_id)]
    ) -> None:
        """撤销当前凭证,不能通过自助重置解除封禁。"""
        await db.execute(
            update(ApiKey)
            .where(ApiKey.user_id == owner, ApiKey.client == config.client, ApiKey.revoked_at.is_(None))
            .values(revoked_at=dt.now())
        )
        await db.commit()

    return router


def create_sdk_dependency(
    *, get_db: Callable, redis: Redis, config: ApiKeyConfig, resolve_user: Callable[[int], Awaitable[object | None]]
) -> Callable:
    """仅绑定数据路由。宿主检查账户状态,代理来源由服务器的可信代理配置解析。"""
    prefix = f"{config.namespace}:sdk:{config.client}"

    async def authenticate(
        request: Request,
        db: Annotated[AsyncSession, Depends(get_db)],
        x_api_key: Annotated[str, Header(min_length=1, max_length=64)],
        x_timestamp: Annotated[str, Header(pattern=r"^[0-9]{1,12}$")],
        x_nonce: Annotated[str, Header(min_length=1, max_length=64)],
        x_signature: Annotated[str, Header(pattern=r"^[a-f0-9]{64}$")],
    ) -> object:
        """返回经过宿主确认的主体,不授予管理员身份。"""
        key = await db.scalar(select(ApiKey).where(ApiKey.access_key == x_api_key, ApiKey.client == config.client))
        ip = request.client.host if request.client else None
        if key is None or key.revoked_at is not None or not ip_in_whitelist(ip, key.ip_whitelist):
            raise AuthenticationError()
        if not verify_signature(
            sign_secret=key.sign_secret,
            method=request.method,
            path=request.url.path,
            query=normalize_query(request.url.query),
            timestamp=x_timestamp,
            nonce=x_nonce,
            body=await request.body(),
            signature=x_signature,
            timestamp_tolerance=config.timestamp_drift_seconds,
        ):
            raise AuthenticationError()
        # 未来时间戳在容差窗口内也有效,必须覆盖从最早到最晚的完整验签窗口。
        if not await redis.set(
            f"{prefix}:nonce:{x_api_key}:{x_nonce}", "1", nx=True,
            ex=nonce_window_seconds(config.timestamp_drift_seconds),
        ):
            raise AuthenticationError()
        user = await resolve_user(key.user_id)
        if user is None:
            raise AuthenticationError()
        now = dt.now()
        limit = key.daily_call_limit if key.daily_call_limit is not None else config.daily_call_limit
        if limit is not None:
            counter = f"{prefix}:daily:{x_api_key}:{now.date()}"
            count = await incr_with_ttl(redis, counter, ttl_seconds=86400)
            if count > limit:
                raise HTTPException(429, "API Key 已达到每日调用上限")
        if key.last_used_at is None or now - key.last_used_at >= timedelta(seconds=config.usage_update_seconds):
            key.last_used_at = now
            key.last_used_ip = ip
            await db.commit()
        return user

    return authenticate
