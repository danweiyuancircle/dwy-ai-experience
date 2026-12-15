"""基于 Boto3 的同步 S3 对象操作。"""

import hashlib
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from os import PathLike, fspath
from pathlib import Path
from tempfile import TemporaryDirectory
from types import TracebackType
from typing import TYPE_CHECKING, Literal, Self
from urllib.parse import parse_qs, quote, urlsplit

from boto3.exceptions import RetriesExceededError, S3UploadFailedError
from boto3.s3.transfer import TransferConfig
from boto3.session import Session
from botocore.auth import S3SigV4QueryAuth
from botocore.awsrequest import AWSRequest
from botocore.config import Config
from botocore.credentials import Credentials
from botocore.exceptions import BotoCoreError, ClientError
from pydantic import BaseModel, ConfigDict, SecretStr, model_validator

if TYPE_CHECKING:
    from .downloads import SignedLink


class S3Config(BaseModel):
    """由调用方提供接入配置,每份配置绑定一个 bucket。

    endpoint_url 须为完整的服务 URL,region 用于 SigV4 签名。
    addressing_style 按供应商要求设置,私有网关可使用 path。
    checksum_mode 应保留 SDK 默认校验能力,已确认兼容问题时才使用 when_required。
    """

    model_config = ConfigDict(extra="forbid", frozen=True, hide_input_in_errors=True)

    endpoint_url: str
    region: str
    bucket: str
    access_key: SecretStr
    secret_key: SecretStr
    addressing_style: Literal["auto", "path", "virtual"] = "auto"
    checksum_mode: Literal["when_supported", "when_required"] = "when_supported"

    @model_validator(mode="after")
    def validate_endpoint(self) -> Self:
        """禁止把凭据放进端点,校验单个存储上下文。"""
        try:
            endpoint = urlsplit(self.endpoint_url)
            port = endpoint.port
        except ValueError:
            raise ValueError("endpoint_url 必须是有效的 HTTP(S) 服务地址") from None
        if (
            endpoint.scheme not in {"http", "https"}
            or not endpoint.hostname
            or endpoint.username is not None
            or endpoint.query
            or endpoint.fragment
            or port == 0
            or any(char.isspace() for char in self.endpoint_url)
        ):
            raise ValueError("endpoint_url 必须是没有凭据、查询参数和片段的 HTTP(S) 服务地址")
        for name in ("region", "bucket", "access_key", "secret_key"):
            value = getattr(self, name)
            if isinstance(value, SecretStr):
                value = value.get_secret_value()
            if not value or any(char.isspace() for char in value):
                raise ValueError(f"{name} 不能为空或包含空白字符")
        return self


@dataclass(frozen=True)
class ObjectInfo:
    """对象的 key 和字节数。ETag 是不透明值,列表响应不提供 Content-Type。"""

    key: str
    size_bytes: int
    etag: str | None
    content_type: str | None = None


class StorageError(RuntimeError):
    """SDK 请求失败时提供操作名及服务端返回的错误标识。"""

    def __init__(
        self,
        operation: str,
        *,
        code: str | None = None,
        status_code: int | None = None,
        request_id: str | None = None,
    ) -> None:
        self.operation = operation
        self.code = code
        self.status_code = status_code
        self.request_id = request_id
        super().__init__(f"S3 {operation} 失败" + (f"({code})" if code else ""))


class ObjectNotFoundError(StorageError):
    """服务端明确报告对象缺失,或对读取请求返回无具体错误码的 404。"""


class AccessDeniedError(StorageError):
    """服务端拒绝访问。没有列举权限时,缺失对象也可能返回 403。"""


@contextmanager
def _storage_errors(operation: str) -> Iterator[None]:
    try:
        yield
    except (ClientError, S3UploadFailedError) as error:
        # Boto3 文件上传在 ClientError 的处理过程中抛出 S3UploadFailedError。
        sdk_error = error if isinstance(error, ClientError) else error.__context__
        if not isinstance(sdk_error, ClientError):
            raise StorageError(operation) from error
        code = sdk_error.response["Error"]["Code"]
        metadata = sdk_error.response["ResponseMetadata"]
        status_code = metadata.get("HTTPStatusCode")
        error_type = StorageError
        if status_code == 403 or code in {"403", "AccessDenied"}:
            error_type = AccessDeniedError
        elif code in {"NoSuchKey", "NotFound", "404"} and operation in {"stat", "download_file"}:
            error_type = ObjectNotFoundError
        raise error_type(operation, code=code, status_code=status_code, request_id=metadata.get("RequestId")) from error
    except (BotoCoreError, RetriesExceededError) as error:
        raise StorageError(operation) from error


def _validate_key(value: str, *, allow_empty: bool = False) -> None:
    if (not value and not allow_empty) or len(value.encode("utf-8")) > 1024:
        raise ValueError("对象 key 必须为 1-1024 个 UTF-8 字节,列举前缀可为空")


def _object_size(size: int | None, operation: str) -> int:
    if size is None or size < 0:
        raise StorageError(operation, code="InvalidResponse")
    return size


class S3Storage:
    """同步访问一个 bucket。每个进程复用实例,并在操作及分页迭代结束后关闭。"""

    def __init__(self, config: S3Config) -> None:
        self._bucket = config.bucket
        self._config = config
        self._client = Session().client(
            "s3",
            endpoint_url=config.endpoint_url,
            region_name=config.region,
            aws_access_key_id=config.access_key.get_secret_value(),
            aws_secret_access_key=config.secret_key.get_secret_value(),
            config=Config(
                signature_version="s3v4",
                s3={"addressing_style": config.addressing_style},
                request_checksum_calculation=config.checksum_mode,
                response_checksum_validation=config.checksum_mode,
            ),
        )
        self._transfer_config = TransferConfig(preferred_transfer_client="classic")

    def __enter__(self) -> Self:
        """在上下文退出时关闭连接。"""
        return self

    def __exit__(
        self, exc_type: type[BaseException] | None, exc: BaseException | None, traceback: TracebackType | None
    ) -> None:
        """释放本实例持有的连接。"""
        self.close()

    def close(self) -> None:
        """释放连接池。调用方须先结束正在进行的操作和迭代。"""
        self._client.close()

    def upload_file(self, key: str, source: str | PathLike[str], *, content_type: str | None = None) -> None:
        """上传本地文件。重复使用 key 时沿用 bucket 的覆盖及版本策略。"""
        _validate_key(key)
        with _storage_errors("upload_file"):
            self._client.upload_file(
                fspath(source),
                self._bucket,
                key,
                ExtraArgs={"ContentType": content_type} if content_type is not None else None,
                Config=self._transfer_config,
            )

    def download_file(self, key: str, destination: str | PathLike[str]) -> None:
        """下载到本地文件,目标父目录须存在。传输成功后才替换目标。"""
        _validate_key(key)
        target = Path(destination)
        # 使用同一文件系统的暂存文件,避免 SDK 在 Windows 上先移除已有目标。
        with TemporaryDirectory(dir=target.parent) as directory, _storage_errors("download_file"):
            staged = Path(directory) / "object"
            self._client.download_file(self._bucket, key, str(staged), Config=self._transfer_config)
            staged.replace(target)

    @property
    def bucket(self) -> str:
        """日志和签名使用同一存储桶标识。"""
        return self._bucket

    def presign_download(self, key: str, qid: str, ttl_seconds: int) -> "SignedLink":
        """S3 路径式 HTTPS GET,签名覆盖 qid,允许客户端自行分段。"""
        from .downloads import SignedLink

        cfg = self._config
        endpoint = urlsplit(cfg.endpoint_url)
        if cfg.addressing_style != "path" or endpoint.scheme != "https" or endpoint.path not in ("", "/"):
            raise ValueError("下载需使用 HTTPS 区域端点和 path 寻址")
        _validate_key(key)
        if any(p in ("", ".", "..") for p in key.split("/")) or "/" in cfg.bucket:
            raise ValueError("非法下载路径")
        if not qid or not 1 <= ttl_seconds <= 3600:
            raise ValueError("无效下载编号或有效期")
        url = f"{cfg.endpoint_url.rstrip('/')}/{quote(cfg.bucket)}/{quote(key)}?qid={quote(qid, safe='')}"
        request = AWSRequest(method="GET", url=url)
        creds = Credentials(cfg.access_key.get_secret_value(), cfg.secret_key.get_secret_value())
        S3SigV4QueryAuth(creds, "s3", cfg.region, expires=ttl_seconds).add_auth(request)
        query = parse_qs(urlsplit(request.url).query)
        issued = datetime.strptime(query["X-Amz-Date"][0], "%Y%m%dT%H%M%SZ").replace(tzinfo=UTC)
        digest = hashlib.sha256(query["X-Amz-Signature"][0].encode()).hexdigest()
        return SignedLink(qid, issued + timedelta(seconds=ttl_seconds), request.url, digest)

    def stat(self, key: str) -> ObjectInfo:
        """用 HeadObject 查询元数据,保留服务端对 403 和 404 的区分。"""
        _validate_key(key)
        with _storage_errors("stat"):
            response = self._client.head_object(Bucket=self._bucket, Key=key)
        size = _object_size(response.get("ContentLength"), "stat")
        return ObjectInfo(key, size, response.get("ETag"), response.get("ContentType"))

    def list_objects(self, prefix: str) -> Iterator[ObjectInfo]:
        """按前缀惰性翻页。传入空前缀列举整个 bucket,调用方须有列举权限。"""
        _validate_key(prefix, allow_empty=True)
        with _storage_errors("list_objects"):
            paginator = self._client.get_paginator("list_objects_v2")
            for page in paginator.paginate(Bucket=self._bucket, Prefix=prefix):
                for item in page.get("Contents", ()):
                    key = item.get("Key")
                    if not key:
                        raise StorageError("list_objects", code="InvalidResponse")
                    yield ObjectInfo(key, _object_size(item.get("Size"), "list_objects"), item.get("ETag"))
