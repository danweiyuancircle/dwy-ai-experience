"""公告的公开读取与管理端点独立装配。"""

from .config import AnnouncementConfig
from .models import Announcement

__all__ = ["Announcement", "AnnouncementConfig", "create_admin_router", "create_public_router"]

from collections.abc import Callable
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi import ApiResponse, PageData

from .schemas import (
    AnnouncementAdminResponse,
    AnnouncementCreateRequest,
    AnnouncementResponse,
    AnnouncementUpdateRequest,
)
from .service import AnnouncementService


def _default_config() -> AnnouncementConfig:
    return AnnouncementConfig()


def create_public_router(*, get_db: Callable, get_config: Callable = _default_config) -> APIRouter:
    """按应用注入数据库和展示上限。"""
    router = APIRouter(prefix="/announcements", tags=["announcements"])

    @router.get("", response_model=ApiResponse[list[AnnouncementResponse]], summary="公告列表")
    async def list_announcements(
        db: Annotated[AsyncSession, Depends(get_db)],
        config: Annotated[AnnouncementConfig, Depends(get_config)],
    ) -> ApiResponse[list[AnnouncementResponse]]:
        """返回当前生效未过期的公告列表(无需登录)。

        过滤:is_active=True 且 published_at <= 当前时间 且 expired_at > 当前时间。
        排序:使用宿主配置的优先级,相同级别按发布时间倒序。
        数量受 AnnouncementConfig.max_active_returned 上限约束。
        """
        service = AnnouncementService(db)
        announcements = await service.list_active(config)
        return ApiResponse.ok([AnnouncementResponse.model_validate(a) for a in announcements])

    return router


def create_admin_router(
    *,
    get_db: Callable,
    require_admin: Callable,
) -> APIRouter:
    """按应用注入数据库与管理员校验依赖,仅挂载到宿主指定的路由组。"""
    router = APIRouter(
        dependencies=[Depends(require_admin)], prefix="/admin/announcements", tags=["admin-announcements"]
    )

    uuid_path = Path(min_length=1, max_length=36, description="公告对外 uuid")

    @router.get(
        "",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[PageData[AnnouncementAdminResponse]],
        summary="公告列表",
    )
    async def list_announcements(
        db: Annotated[AsyncSession, Depends(get_db)],
        page: Annotated[int, Query(ge=1)] = 1,
        page_size: Annotated[int, Query(ge=1, le=100)] = 50,
    ) -> ApiResponse[PageData[AnnouncementAdminResponse]]:
        """分页列出全部公告,含下架与未生效。"""
        items, total = await AnnouncementService(db).list_announcements(page, page_size)
        return ApiResponse.page(
            [AnnouncementAdminResponse.model_validate(item) for item in items],
            total,
            page,
            page_size,
        )

    @router.post(
        "",
        status_code=status.HTTP_201_CREATED,
        response_model=ApiResponse[AnnouncementAdminResponse],
        summary="创建公告",
    )
    async def create_announcement(
        body: AnnouncementCreateRequest,
        db: Annotated[AsyncSession, Depends(get_db)],
    ) -> ApiResponse[AnnouncementAdminResponse]:
        """新建即上架,展示窗口由生效/过期时间决定。"""
        ann = await AnnouncementService(db).create_announcement(
            title=body.title,
            content=body.content,
            level=body.level,
            published_at=body.published_at,
            expired_at=body.expired_at,
        )
        return ApiResponse.ok(AnnouncementAdminResponse.model_validate(ann))

    @router.patch(
        "/{announcement_uuid}",
        status_code=status.HTTP_200_OK,
        response_model=ApiResponse[AnnouncementAdminResponse],
        summary="更新公告",
    )
    async def update_announcement(
        body: AnnouncementUpdateRequest,
        db: Annotated[AsyncSession, Depends(get_db)],
        announcement_uuid: str = uuid_path,
    ) -> ApiResponse[AnnouncementAdminResponse]:
        """只写传入字段。is_active 用于重新上架。"""
        fields = body.model_dump(exclude_none=True)
        ann = await AnnouncementService(db).update_announcement(announcement_uuid, fields)
        return ApiResponse.ok(AnnouncementAdminResponse.model_validate(ann))

    @router.delete(
        "/{announcement_uuid}",
        status_code=status.HTTP_204_NO_CONTENT,
        summary="删除公告",
    )
    async def delete_announcement(
        db: Annotated[AsyncSession, Depends(get_db)],
        announcement_uuid: str = uuid_path,
    ) -> None:
        """从库中移除。下架用 PATCH is_active=false,删除后列表和顶栏都不再出现。"""
        await AnnouncementService(db).delete_announcement(announcement_uuid)

    return router
