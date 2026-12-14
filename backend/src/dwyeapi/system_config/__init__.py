"""独立注册配置中心,数据库迁移由宿主执行。"""

from .cache import ConfigCache, ConfigCacheConfig
from .models import SystemConfigItem

__all__ = ["ConfigCache", "ConfigCacheConfig", "ConfigCenterConfig", "SystemConfigItem", "create_config_router"]

from collections.abc import Callable, Mapping
from typing import Annotated

from fastapi import APIRouter, Depends, Path, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi import ApiResponse
from dwyeapi.exceptions import NotFoundError

from .schemas import (
    ConfigFieldChange,
    ConfigFieldRow,
    ConfigFieldUpdate,
    ConfigGroupDetail,
    ConfigGroupListPayload,
    ConfigGroupUpdate,
)
from .service import (
    fetch_config_group,
    fetch_config_groups,
    patch_config_group_values,
)


class ConfigCenterConfig(BaseModel):
    """管理页面的摘要展示策略。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    highlight_limit: int = Field(default=3, ge=0, le=40)


_DEFAULT_CENTER = ConfigCenterConfig()


def create_config_router(
    *,
    get_db: Callable,
    require_admin: Callable,
    groups: Mapping[str, type[BaseModel]],
    cache: ConfigCache | None = None,
    config: ConfigCenterConfig = _DEFAULT_CENTER,
) -> APIRouter:
    """按应用注入数据库与管理员校验依赖,仅挂载到宿主指定的路由组。"""
    registry = dict(groups)

    def group_model(key: str) -> type[BaseModel]:
        if key not in registry:
            raise NotFoundError("配置场景")
        return registry[key]

    router = APIRouter(dependencies=[Depends(require_admin)], prefix="/admin/system-config", tags=["system-config"])

    group_path = Path(min_length=1, max_length=128, description="场景 key")
    field_path = Path(min_length=1, max_length=64, description="字段名")

    @router.get(
        "/groups",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[ConfigGroupListPayload],
        summary="配置场景列表",
    )
    async def list_groups(
        db: Annotated[AsyncSession, Depends(get_db)],
    ) -> ApiResponse[ConfigGroupListPayload]:
        """列出全部 group_key 场景。"""
        items = await fetch_config_groups(db, config.highlight_limit, tuple(registry))
        return ApiResponse.ok(ConfigGroupListPayload(items=items))

    @router.get(
        "/groups/{group_key}",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[ConfigGroupDetail],
        summary="场景下的配置项",
    )
    async def get_group(
        db: Annotated[AsyncSession, Depends(get_db)],
        group_key: str = group_path,
    ) -> ApiResponse[ConfigGroupDetail]:
        """一个场景的全部字段。"""
        group_model(group_key)
        return ApiResponse.ok(await fetch_config_group(db, group_key))

    @router.patch(
        "/groups/{group_key}",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[ConfigGroupDetail],
        summary="一次保存一个场景",
    )
    async def update_group(
        body: ConfigGroupUpdate,
        db: Annotated[AsyncSession, Depends(get_db)],
        group_key: str = group_path,
    ) -> ApiResponse[ConfigGroupDetail]:
        """校验全部通过才写入。有一项不合法,这一组都不改。"""
        detail = await patch_config_group_values(db, group_key, body.items, model=group_model(group_key), cache=cache)
        return ApiResponse.ok(detail)

    @router.patch(
        "/groups/{group_key}/fields/{field_key}",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[ConfigFieldRow],
        summary="更新单个配置项",
    )
    async def update_field(
        body: ConfigFieldUpdate,
        db: Annotated[AsyncSession, Depends(get_db)],
        group_key: str = group_path,
        field_key: str = field_path,
    ) -> ApiResponse[ConfigFieldRow]:
        """只改 value,边界按该行校验。"""
        detail = await patch_config_group_values(
            db,
            group_key,
            [ConfigFieldChange(field_key=field_key, value=body.value)],
            model=group_model(group_key),
            cache=cache,
        )
        row = next(item for item in detail.items if item.field_key == field_key)
        return ApiResponse.ok(row)

    return router
