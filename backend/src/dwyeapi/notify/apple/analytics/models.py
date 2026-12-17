"""宿主显式配置与不可变的官方报表快照；缺失数据不冒充零。"""

from datetime import date
from decimal import Decimal
from typing import Annotated, Literal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    SecretStr,
    StringConstraints,
    field_validator,
    model_validator,
)

from ..appearance import NotificationAppName
from ..config import ASCAppID, NotificationSettings

_AccountCount = Annotated[int, Field(ge=0)]
_Identifier = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=255)]


class SalesHistoryConfig(BaseModel):
    """应用的 Sales and Trends 历史起点（太平洋日期）及买断商品标识。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    start_date: date
    buyout_product_ids: tuple[_Identifier, ...]
    subscription_start_date: date | None = None

    @model_validator(mode="after")
    def validate_history_dates(self):
        """订阅上架日须位于该应用的销售历史内。"""
        if self.subscription_start_date is not None and self.subscription_start_date < self.start_date:
            raise ValueError("Subscription history cannot start before app sales history")
        return self


class AppleSalesTotals(BaseModel):
    """截至报告日的买断成交笔数、付费订阅人数。缺少完整历史的指标保留 None。"""

    model_config = ConfigDict(extra="forbid", frozen=True, strict=True)
    buyout_units: _AccountCount | None = None
    paid_subscribers: _AccountCount | None = None
    paid_subscribers_by_duration: dict[Literal["month", "year", "other"], _AccountCount] | None = None

    @model_validator(mode="after")
    def validate_subscriber_breakdown(self):
        """提供期限拆分时，三类必须完整并与同一来源的总人数相符。"""
        counts = self.paid_subscribers_by_duration
        if counts is not None and (counts.keys() != {"month", "year", "other"}
                                   or sum(counts.values()) != self.paid_subscribers):
            raise ValueError("Subscriber duration counts must cover the paid subscriber total")
        return self


class PaidUserSummary(BaseModel):
    """宿主截至 UTC 期末的已记录账号数，按应用和类别去重。

    current 为互斥的期末买断和仅订阅人数。cumulative 为可重叠的历史买断和订阅人数，
    单项未知为 None，已确认无人为 0。
    """

    model_config = ConfigDict(extra="forbid", frozen=True, strict=True)
    current: tuple[_AccountCount, _AccountCount] | None = None
    cumulative: tuple[_AccountCount | None, _AccountCount | None] | None = None


class AnalyticsCollectionError(Exception):
    """只传播固定错误码，隐藏签名下载地址和 Apple 响应。"""

    def __init__(self, code: str):
        self.code = code
        super().__init__(code)


class AnalyticsApp(BaseModel):
    """宿主提供的应用名称，最多 128 字符。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    name: str = Field(min_length=1, max_length=128)
    notification_name: NotificationAppName | None = None
    sales_history: SalesHistoryConfig | None = None
    daily_report_enabled: bool = Field(
        default=True, strict=True, description="关闭时保留每日采集，仅周一发送经营周报",
    )


class AppleAnalyticsConfig(NotificationSettings):
    """仅消费显式配置；定时使用指定时区，固定取前两天的 Apple UTC 统计日报表。"""

    model_config = ConfigDict(extra="forbid", frozen=True)
    apps: dict[ASCAppID, AnalyticsApp] = Field(min_length=1, max_length=100)
    issuer_id: str = Field(
        min_length=36, max_length=36, pattern=r"^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$"
    )
    key_id: str = Field(min_length=10, max_length=10, pattern=r"^[A-Z0-9]{10}$")
    private_key: SecretStr = Field(min_length=1, max_length=16384, repr=False)
    vendor_number: _Identifier | None = None
    timezone: str = Field(default="Asia/Shanghai", min_length=1, max_length=128)
    send_hour: int = Field(default=8, ge=0, le=23, strict=True)
    send_minute: int = Field(default=30, ge=0, le=59, strict=True)
    retention_days: int = Field(default=400, ge=7, le=3650, strict=True)
    focused_reports: bool = Field(
        default=False, strict=True, description="日报只列成交与收益，周报只发评分，累计留给月报",
    )
    revenue_reports_enabled: bool = Field(
        default=False, strict=True, description="发送 Apple 完整收入周报和自然月报",
    )

    @model_validator(mode="after")
    def require_sales_vendor(self):
        """启用 Sales and Trends 的账号必须提供对应的供应商编号。"""
        if self.vendor_number is None and any(app.sales_history is not None for app in self.apps.values()):
            raise ValueError("Sales history requires a vendor number")
        return self

    @field_validator("timezone")
    @classmethod
    def validate_timezone(cls, value: str) -> str:
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("Invalid analytics timezone") from None
        return value


class AnalyticsValue(BaseModel):
    """数值连同来源和可用性保存；缺失值不得由调用方补零。"""

    model_config = ConfigDict(extra="forbid", frozen=True, allow_inf_nan=False)
    value: Decimal | None = None
    status: Literal["available", "pending", "unavailable", "not_applicable"] = "unavailable"
    currency: str | None = Field(default=None, pattern=r"^[A-Z]{3}$")
    source: str = Field(default="", max_length=256)


class AppleBusinessSnapshot(BaseModel):
    """单应用单 UTC 日期的替换版本；金额统一使用 Decimal。"""

    model_config = ConfigDict(extra="forbid", frozen=True, allow_inf_nan=False)
    app_id: ASCAppID
    report_date: date
    metrics: dict[str, AnalyticsValue]
    breakdowns: dict[str, dict[str, Decimal]] = Field(default_factory=dict)
    notes: tuple[str, ...] = ()
