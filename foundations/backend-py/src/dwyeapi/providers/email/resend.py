"""Resend Email Provider -- 基于 resend-python SDK 的 async API。

需要 `pip install dwyeapi[email-resend]` 才能使用。
"""

from typing import Literal

import redis.asyncio as aioredis

from dwyeapi.logger import get_logger
from dwyeapi.providers.email.base import DEFAULT_CODE_LENGTH, DEFAULT_CODE_TTL, EmailProviderBase
from dwyeapi.providers.email.config import EmailSettings

logger = get_logger(__name__)


class EResendEmailProvider(EmailProviderBase):
    """基于 Resend SDK 的 Email Provider。

    使用 `resend.Emails.send_async` 原生 async API,底层 httpx 不阻塞事件循环。
    resend SDK 的 api_key 存在模块全局变量上,多实例会相互覆盖;装配层只实例化一次,不存在竞争。
    """

    def __init__(
        self,
        api_key: str,
        from_email: str,
        subject: str = "验证码",
        code_ttl: int = DEFAULT_CODE_TTL,
        code_length: int = DEFAULT_CODE_LENGTH,
        brand_name: str = "",
        brand_tagline: str = "",
        brand_url: str = "",
        brand_slogan: str = "",
        support_email: str = "",
        redis: aioredis.Redis | None = None,
        require_common_domain: bool = True,
        extra_allow_domains: tuple[str, ...] = (),
        allow_edu: bool = True,
        allow_edu_cn: bool = True,
        *,
        subject_en: str = "Verification code",
        brand_tagline_en: str = "",
        brand_slogan_en: str = "",
    ) -> None:
        """初始化 Resend Provider。

        Args:
            api_key: Resend 控制台颁发的 API Key。
            from_email: 发件邮箱(必须使用 Resend 已验证的域名)。
            subject: 中文邮件主题。
            code_ttl: 验证码有效期(秒)。
            code_length: 验证码位数。
            brand_name: 品牌名,影响发件人显示名("brand_name <from_email>")与 HTML/text 模板。
            brand_tagline: 品牌副标语。
            brand_url: 品牌官网。
            brand_slogan: 页脚说明。
            support_email: 客服邮箱。
            redis: 可选显式注入的 Redis 连接。
            require_common_domain: 发码前是否校验常见邮箱域名.默认 True.
            extra_allow_domains: 额外放行域名.默认空.
            allow_edu: 是否放行美国 ``.edu``.默认 True.
            allow_edu_cn: 是否放行 ``*.edu.cn``.默认 True.
            subject_en: 英文邮件主题;未传语言时使用英文。
            brand_tagline_en: 英文品牌副标语;空串时省略。
            brand_slogan_en: 英文页脚说明;空串时省略。

        Raises:
            ImportError: 未安装 resend 包时抛出,提示用户安装对应 extra。
        """
        super().__init__(
            code_ttl=code_ttl,
            code_length=code_length,
            brand_name=brand_name,
            brand_tagline=brand_tagline,
            brand_url=brand_url,
            brand_slogan=brand_slogan,
            support_email=support_email,
            redis=redis,
            require_common_domain=require_common_domain,
            extra_allow_domains=extra_allow_domains,
            allow_edu=allow_edu,
            allow_edu_cn=allow_edu_cn,
            brand_tagline_en=brand_tagline_en,
            brand_slogan_en=brand_slogan_en,
        )
        try:
            import resend
        except ImportError as e:
            raise ImportError("使用 EResendEmailProvider 需要安装: pip install dwyeapi[email-resend]") from e
        resend.api_key = api_key
        self._resend = resend
        self._from = f"{brand_name} <{from_email}>" if brand_name else from_email
        self._subject = subject
        self._subject_en = subject_en

    async def _send(self, target: str, code: str, *, language: Literal["zh", "en"] = "en") -> bool:
        """调用 Resend API 发送邮件 -- 同时附 HTML 与 text,优化反垃圾评分。"""
        params = {
            "from": self._from,
            "to": [target],
            "subject": self._subject if language == "zh" else self._subject_en,
            "html": self._render_code_html(code, language=language),
            "text": self._render_code_text(code, language=language),
        }
        return await self._deliver(params)

    async def send_notice(self, target: str, subject: str, text: str) -> bool:
        """向已验证的邮箱发送纯文本通知,不读写验证码。失败返回 False。"""
        return await self._deliver({"from": self._from, "to": [target], "subject": subject, "text": text})

    async def _deliver(self, params: dict) -> bool:
        try:
            resp = await self._resend.Emails.send_async(params)
            logger.info("Resend email sent: message_id=%s", resp.get("id"))
            return True
        except Exception as exc:
            logger.error("Resend email failed: error_type=%s", type(exc).__name__)
            return False


def build_resend_provider(settings: EmailSettings) -> EResendEmailProvider:
    """注册表回调:校验 Resend 配置后构造实例。

    工厂只按名查表,通道特有校验留在本函数,避免 factory.py 写死 if resend。
    """
    if not settings.resend.api_key:
        raise ValueError("EMAIL__RESEND__API_KEY 未配置")
    if not settings.resend.from_email:
        raise ValueError("EMAIL__RESEND__FROM_EMAIL 未配置")
    return EResendEmailProvider(
        api_key=settings.resend.api_key,
        from_email=settings.resend.from_email,
        subject=settings.resend.subject,
        subject_en=settings.resend.subject_en,
        code_ttl=settings.code_ttl,
        code_length=settings.code_length,
        brand_name=settings.brand_name,
        brand_tagline=settings.brand_tagline,
        brand_tagline_en=settings.brand_tagline_en,
        brand_url=settings.brand_url,
        brand_slogan=settings.brand_slogan,
        brand_slogan_en=settings.brand_slogan_en,
        support_email=settings.support_email,
        require_common_domain=settings.require_common_domain,
        extra_allow_domains=settings.extra_allow_domain_list(),
        allow_edu=settings.allow_edu,
        allow_edu_cn=settings.allow_edu_cn,
    )
