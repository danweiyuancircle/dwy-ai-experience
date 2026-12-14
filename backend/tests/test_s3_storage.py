"""通过公开接口和 Boto3 Stubber 验证通用 S3 客户端。"""

from io import BytesIO

import pytest
from boto3.s3.transfer import TransferConfig
from botocore.response import StreamingBody
from botocore.stub import ANY, Stubber

from dwyeapi.storage import AccessDeniedError, ObjectNotFoundError, S3Config, S3Storage, StorageError

CONFIG = S3Config(
    endpoint_url="https://s3.example.test:443/",
    region="test-region",
    bucket="test-bucket",
    access_key="test-access-key",
    secret_key="test-secret-key",
    addressing_style="path",
)


@pytest.fixture
def storage_and_stub():
    """使用真实 SDK 客户端,拦截其网络请求。"""
    with S3Storage(CONFIG) as storage, Stubber(storage._client) as stub:
        yield storage, stub
        stub.assert_no_pending_responses()


def test_upload_stat_and_download(storage_and_stub, tmp_path):
    storage, stub = storage_and_stub
    source = tmp_path / "source.txt"
    target = tmp_path / "copy.txt"
    payload = b"example content"
    source.write_bytes(payload)
    target.write_bytes(b"previous content")
    key = "examples/测试.txt"
    object_params = {"Bucket": CONFIG.bucket, "Key": key}
    metadata = {"ContentLength": len(payload), "ETag": '"etag"', "ContentType": "text/plain"}
    stub.add_response(
        "put_object",
        {},
        {**object_params, "ContentType": "text/plain", "Body": ANY, "ChecksumAlgorithm": "CRC32"},
    )
    stub.add_response("head_object", metadata, object_params)
    stub.add_response("head_object", metadata, object_params)
    stub.add_response(
        "get_object",
        {"ContentLength": len(payload), "Body": StreamingBody(BytesIO(payload), len(payload))},
        object_params,
    )

    storage.upload_file(key, source, content_type="text/plain")
    info = storage.stat(key)
    assert (info.key, info.size_bytes, info.etag, info.content_type) == (key, len(payload), '"etag"', "text/plain")
    storage.download_file(key, target)
    assert target.read_bytes() == payload


def test_large_upload_uses_sdk_multipart(storage_and_stub, tmp_path):
    storage, stub = storage_and_stub
    source = tmp_path / "large.bin"
    with source.open("wb") as handle:
        handle.truncate(TransferConfig().multipart_threshold)
    stub.add_response("create_multipart_upload", {"UploadId": "upload-id"})
    stub.add_response("upload_part", {"ETag": '"part-etag"'})
    stub.add_response("complete_multipart_upload", {})

    storage.upload_file("large.bin", source)


def test_lists_all_pages(storage_and_stub):
    storage, stub = storage_and_stub
    params = {"Bucket": CONFIG.bucket, "Prefix": "examples/"}
    stub.add_response(
        "list_objects_v2",
        {
            "IsTruncated": True,
            "NextContinuationToken": "next",
            "Contents": [{"Key": "examples/a", "Size": 1, "ETag": '"a"'}],
        },
        params,
    )
    stub.add_response(
        "list_objects_v2",
        {"IsTruncated": False, "Contents": [{"Key": "examples/b", "Size": 2}]},
        {**params, "ContinuationToken": "next"},
    )

    assert [(item.key, item.size_bytes) for item in storage.list_objects("examples/")] == [
        ("examples/a", 1),
        ("examples/b", 2),
    ]


@pytest.mark.parametrize(("status_code", "error_type"), [(403, AccessDeniedError), (404, ObjectNotFoundError)])
def test_head_object_keeps_provider_error_status(storage_and_stub, status_code, error_type):
    storage, stub = storage_and_stub
    stub.add_client_error(
        "head_object",
        service_error_code=str(status_code),
        http_status_code=status_code,
        expected_params={"Bucket": CONFIG.bucket, "Key": "missing"},
        response_meta={"RequestId": "request-123"},
    )

    with pytest.raises(error_type) as error:
        storage.stat("missing")
    assert (error.value.status_code, error.value.request_id) == (status_code, "request-123")


def test_missing_size_is_a_storage_error(storage_and_stub):
    storage, stub = storage_and_stub
    stub.add_response("head_object", {}, {"Bucket": CONFIG.bucket, "Key": "object"})
    stub.add_response(
        "list_objects_v2",
        {"Contents": [{"Key": "object"}]},
        {"Bucket": CONFIG.bucket, "Prefix": ""},
    )

    with pytest.raises(StorageError) as head_error:
        storage.stat("object")
    with pytest.raises(StorageError) as list_error:
        list(storage.list_objects(""))
    assert head_error.value.code == list_error.value.code == "InvalidResponse"


def test_failed_download_keeps_destination(storage_and_stub, tmp_path):
    storage, stub = storage_and_stub
    target = tmp_path / "existing.txt"
    target.write_bytes(b"existing data")
    params = {"Bucket": CONFIG.bucket, "Key": "private"}
    stub.add_response("head_object", {"ContentLength": 3}, params)
    stub.add_client_error(
        "get_object",
        service_error_code="AccessDenied",
        http_status_code=403,
        expected_params=params,
    )

    with pytest.raises(AccessDeniedError):
        storage.download_file("private", target)
    assert target.read_bytes() == b"existing data"
    assert list(tmp_path.iterdir()) == [target]


def test_failed_upload_keeps_provider_error(storage_and_stub, tmp_path):
    storage, stub = storage_and_stub
    source = tmp_path / "source.txt"
    source.write_bytes(b"example content")
    stub.add_client_error(
        "put_object",
        service_error_code="AccessDenied",
        http_status_code=403,
        response_meta={"RequestId": "upload-request"},
    )

    with pytest.raises(AccessDeniedError) as error:
        storage.upload_file("private", source)
    assert (error.value.operation, error.value.status_code, error.value.request_id) == (
        "upload_file",
        403,
        "upload-request",
    )


def test_config_and_key_validation(storage_and_stub):
    storage, _ = storage_and_stub
    assert CONFIG.access_key.get_secret_value() not in repr(CONFIG)
    assert CONFIG.secret_key.get_secret_value() not in repr(CONFIG)
    with pytest.raises(ValueError, match="endpoint_url"):
        S3Config(**(CONFIG.model_dump() | {"endpoint_url": "https://user:password@s3.example.test:443/"}))
    with pytest.raises(ValueError, match="UTF-8"):
        storage.stat("长" * 342)


def test_storage_redacts_json_and_forbids_unknown_options():
    assert CONFIG.secret_key.get_secret_value() not in CONFIG.model_dump_json()
    with pytest.raises(ValueError):
        S3Config(**CONFIG.model_dump(), unknown=True)
