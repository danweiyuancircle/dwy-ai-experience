"""公告管理服务。"""

from datetime import datetime

from sqlalchemy import case, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from dwyeapi import dt
from dwyeapi.exceptions import BusinessError, NotFoundError
from dwyeapi.logger import get_logger

from .config import AnnouncementConfig
from .models import Announcement

logger = get_logger(__name__)


# level 优先级映射:数值越小越优先
class AnnouncementService:
    """公告管理服务。"""

    def __init__(self, db: AsyncSession) -> None:
        """初始化 AnnouncementService。

        Args:
            db (AsyncSession): 异步数据库会话。示例:``AsyncSession``。
        """
        self.db = db

    async def list_active(self, config: AnnouncementConfig) -> list[Announcement]:
        """获取当前生效的公告列表。

        过滤条件:
        - is_active 为 True
        - published_at <= 当前时间(已到生效时间)
        - expired_at > 当前时间(尚未过期)

        排序:level 优先级(maintenance > warning > info),相同 level 按 published_at 倒序。
        数量受 config.max_active_returned 上限约束。

        Returns:
            list[Announcement]: 符合条件的公告列表,已按优先级和时间排序。
        """
        now = dt.now()

        level_order = case(
            {name: rank for rank, name in enumerate(config.level_priority)},
            value=Announcement.level,
            else_=len(config.level_priority),
        )

        stmt = (
            select(Announcement)
            .where(
                Announcement.is_active.is_(True),
                Announcement.published_at <= now,
                Announcement.expired_at > now,
            )
            .order_by(level_order, Announcement.published_at.desc())
            .limit(config.max_active_returned)
        )
        result = await self.db.execute(stmt)
        return list(result.scalars().all())

    async def list_announcements(self, page: int, page_size: int) -> tuple[list[Announcement], int]:
        """分页查询全部公告(含未生效 / 已过期 / 已停用,运营需看全量)。

        Args:
            page (int): 页码,从 1 开始。取值范围 ``[1, 2^31-1]``。示例:``1``。
            page_size (int): 每页条数。枚举 ``{20, 50, 100}``。示例:``20``。

        Returns:
            tuple[list[Announcement], int]: (当前页公告列表, 命中总数),按 published_at 倒序。
        """
        total = await self.db.scalar(select(func.count()).select_from(Announcement))
        offset = (page - 1) * page_size
        stmt = select(Announcement).order_by(Announcement.published_at.desc()).offset(offset).limit(page_size)
        rows = (await self.db.execute(stmt)).scalars().all()
        return list(rows), int(total or 0)

    async def create_announcement(
        self,
        *,
        title: str,
        content: str,
        level: str,
        published_at: datetime,
        expired_at: datetime,
    ) -> Announcement:
        """创建公告。

        Args:
            title (str): 标题。长度 ``[1, 100]``。示例:``"系统维护通知"``。
            content (str): 正文。长度 ``[1, 5000]``。示例:``"今晚 22:00 维护"``。
            level (str): 级别,枚举 ``{"info", "warning", "maintenance"}``。示例:``"maintenance"``。
            published_at (datetime): 生效时间(含)。示例:``2026-05-24T22:00:00``。
            expired_at (datetime): 过期时间(不含)。示例:``2026-05-25T02:00:00``。

        Returns:
            Announcement: 创建后的公告对象。

        Raises:
            BusinessError: expired_at 不晚于 published_at。
        """
        if expired_at <= published_at:
            raise BusinessError("过期时间必须晚于生效时间", "INVALID_TIME_WINDOW")
        ann = Announcement(
            title=title,
            content=content,
            level=level,
            published_at=published_at,
            expired_at=expired_at,
            is_active=True,
        )
        self.db.add(ann)
        await self.db.commit()
        await self.db.refresh(ann)
        return ann

    async def get_announcement(self, announcement_uuid: str) -> Announcement:
        """查询公告详情。

        Args:
            announcement_uuid (str): 公告对外 uuid。长度 ``[1, 36]``。示例:``"a1b2c3d4-..."``。

        Returns:
            Announcement: 公告对象。

        Raises:
            NotFoundError: 公告不存在。
        """
        result = await self.db.execute(select(Announcement).where(Announcement.uuid == announcement_uuid))
        ann = result.scalar_one_or_none()
        if ann is None:
            raise NotFoundError("公告")
        return ann

    async def update_announcement(self, announcement_uuid: str, fields: dict) -> Announcement:
        """更新公告(只写传入的非 None 字段)。

        Args:
            announcement_uuid (str): 公告对外 uuid。长度 ``[1, 36]``。示例:``"a1b2c3d4-..."``。
            fields (dict): 待更新字段字典(已剔除 None)。示例:``{"is_active": False}``。

        Returns:
            Announcement: 更新后的公告对象。

        Raises:
            NotFoundError: 公告不存在。
            BusinessError: 改动后 expired_at 不晚于 published_at。
        """
        ann = await self.get_announcement(announcement_uuid)
        for key, value in fields.items():
            setattr(ann, key, value)
        if ann.expired_at <= ann.published_at:
            raise BusinessError("过期时间必须晚于生效时间", "INVALID_TIME_WINDOW")
        await self.db.commit()
        await self.db.refresh(ann)
        return ann

    async def delete_announcement(self, announcement_uuid: str) -> None:
        """从库中移除公告。下架走更新 is_active,删除不可恢复。

        Args:
            announcement_uuid (str): 公告对外 uuid。长度 ``[1, 36]``。示例:``"a1b2c3d4-e5f6-7890-abcd-ef1234567890"``。

        Raises:
            NotFoundError: 公告不存在。
        """
        ann = await self.get_announcement(announcement_uuid)
        await self.db.delete(ann)
        await self.db.commit()
        logger.info("announcement deleted uuid=%s", announcement_uuid)
