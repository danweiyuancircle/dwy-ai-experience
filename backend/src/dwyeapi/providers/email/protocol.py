"""Email Provider Protocol。"""

from typing import Literal, Protocol


class EmailProvider(Protocol):
    """邮箱验证码服务抽象接口。

    内置与自定义走同一注册表;通过 `make_email_provider(settings.email)` 按名构造。
    业务可通过 `register_email_provider` 注入自定义实现,无需改 eapi。
    """

    async def send_code(self, target: str, *, language: Literal["zh", "en"] = "en") -> bool:
        """生成并发送邮箱验证码。

        Args:
            target: 收件邮箱.发信用原地址;Redis key 走 ``canonicalize_email``.
            language: 本次邮件语言,中文为 zh,其他请求由边界归一化为 en;默认英文。

        Returns:
            发送成功 True,失败 False(异常已记录日志)。
        """
        ...

    async def verify_code(self, target: str, code: str, *, max_attempts: int | None = None) -> bool:
        """校验邮箱验证码,成功后一次性删除。

        Args:
            target: 收件邮箱(Gmail 别名与发码时同一收件箱即可).
            code: 用户提交的验证码。
            max_attempts: 单次发码的失败上限,达限后继续校验抛出 CODE_LOCKED。

        Returns:
            匹配且未过期返回 True,否则 False。
        """
        ...
