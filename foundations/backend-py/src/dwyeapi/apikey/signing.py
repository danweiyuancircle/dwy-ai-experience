r"""HMAC-SHA256 请求签名校验(纯算法,零依赖)。

签名字符串格式(与 SDK / 前端统一):
    {METHOD}\\n{PATH}\\n{QUERY}\\n{TIMESTAMP}\\n{NONCE}\\n{BODY_HASH}

空 body 时 body_hash 为空字符串。
"""

import hashlib
import hmac
import ipaddress
import json
import time
from urllib.parse import parse_qsl, urlencode


def nonce_window_seconds(timestamp_tolerance: int) -> int:
    """双向验签容差包含两个端点,去重记录须覆盖完整有效期。"""
    return 2 * timestamp_tolerance + 1


def _body_hash(body: bytes | None) -> str:
    """计算请求体的 SHA256 哈希,空 body 时返回空字符串。"""
    if not body:
        return ""
    return hashlib.sha256(body).hexdigest()


def verify_signature(
    *,
    sign_secret: str,
    method: str,
    path: str,
    query: str,
    timestamp: str,
    nonce: str,
    body: bytes | None,
    signature: str,
    timestamp_tolerance: int,
) -> bool:
    """校验请求签名。

    Args:
        sign_secret: HMAC 密钥(用户的 sign_secret)。
        method: HTTP 方法。
        path: 请求路径。
        query: 查询参数字符串。
        timestamp: 请求时间戳。
        nonce: 请求随机数。
        body: 请求体字节。
        signature: 客户端提交的签名。
        timestamp_tolerance: 时间戳容差(秒),默认 300;调用方可由配置覆盖。

    Returns:
        签名是否有效。
    """
    try:
        ts = int(timestamp)
    except (ValueError, TypeError):
        return False

    now = int(time.time())
    if abs(now - ts) > timestamp_tolerance:
        return False

    body_hash = _body_hash(body)
    sign_string = f"{method.upper()}\n{path}\n{query}\n{timestamp}\n{nonce}\n{body_hash}"

    expected = hmac.new(
        sign_secret.encode("utf-8"),
        sign_string.encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()

    return hmac.compare_digest(expected, signature)


def normalize_query(raw_query: str) -> str:
    """把 URL query 串按 (key, value) 字母序排序后重新 urlencode。

    SDK 端约定按 sorted 字母序签名,但 httpx 按 dict 插入序生成 URL,
    导致后端从 request.url.query 取到的原始顺序与签名串不一致。
    后端在验签前做同样的规范化,任何遵循"sorted query 签名"协议的客户端都能验过。

    使用 ``parse_qsl(keep_blank_values=True)`` 保留空值参数;多值参数(同一 key
    多次)按 (key, value) 元组稳定排序,保留全部值。

    Args:
        raw_query (str): ``request.url.query`` 取到的原始 query 字符串(不含 ``?``)。
            长度 ``[0, 8192]``。示例:``"b=2&a=1"``。
    Returns:
        str: 规范化后的 query 字符串;raw_query 为空时返回空串。示例:``"a=1&b=2"``。
    """
    if not raw_query:
        return ""
    pairs = parse_qsl(raw_query, keep_blank_values=True)
    return urlencode(sorted(pairs))


def ip_in_whitelist(ip: str | None, whitelist_json: str | None) -> bool:
    r"""校验来源 IP 是否在白名单 CIDR 范围内。

    whitelist_json 为 JSON 字符串数组,如 ``["192.0.2.0/24", "198.51.100.0/24"]``。
    支持 IPv4 / IPv6 CIDR。

    损坏 JSON、非数组、IP 解析失败一律返回 False(保守拒绝),
    避免数据脏导致策略静默失效。

    Args:
        ip (str | None): 来源 IP 字符串。示例:``"192.0.2.10"``。
        whitelist_json (str | None): 白名单 JSON 字符串;None 或空串视为不限。
            示例:``"[\\"198.51.100.0/24\\"]"``。
    Returns:
        bool: 是否允许通过。
    """
    if not whitelist_json:
        return True
    try:
        cidrs = json.loads(whitelist_json)
    except json.JSONDecodeError:
        return False
    if not isinstance(cidrs, list) or not cidrs:
        return False
    if ip is None:
        return False
    try:
        addr = ipaddress.ip_address(ip)
    except ValueError:
        return False
    for cidr in cidrs:
        try:
            if addr in ipaddress.ip_network(cidr, strict=False):
                return True
        except ValueError:
            continue
    return False
