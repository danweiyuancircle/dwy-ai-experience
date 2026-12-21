# 计量下载

`dwyeapi.downloads` 负责签发、按请求计量、重放去重和宽限期结算。使用 S3 存储时安装 `dwyeapi[storage]`。签发前由应用执行迁移，模型为 `Download`、`Receipt`、`ProcessedLog`，它们注册在 `dwyeapi.database.Base.metadata`。业务项目负责用户外键。

## 装配

```python
from dwyeapi.downloads import DownloadConfig, DownloadManager, SQLAlchemyDownloadRepository
from dwyeapi.storage import S3Storage


def build_manager(storage: S3Storage, logs, authorization, quota, sessions) -> DownloadManager:
    return DownloadManager(
        storage=storage,
        access_logs=logs,
        authorization=authorization,
        quota=quota,
        repository=SQLAlchemyDownloadRepository(sessions),
        config=DownloadConfig(
            ttl_seconds=300,
            reconcile_interval_seconds=300,
            settlement_grace_seconds=3600,
        ),
    )
```

应用在生命周期内创建一个管理器，使用 `asyncio.create_task(manager.run())` 启动定时任务，退出前取消并等待任务，再关闭存储客户端。若用外部调度器则只调 `await manager.reconcile()`。推荐每个来源只有一个调度实例。

调用 `await manager.issue(user_id=uid, resource="book", resource_id=book_id, channel="web")`。只返回 qid、url、expires_at，响应应禁止缓存。查询使用 `await manager.get_download(user_id=uid, qid=qid)`。身份取自认证会话。签名链接在有效期内可多次使用，转发后的流量也计到申请人。

## 扩展边界

- AuthorizationProvider 将资源 ID 解析为授权对象键，拒绝任意路径、旧版本越权和日志前缀。
- StorageProvider 返回可信对象大小与带 qid 的有效期签名。S3Storage 支持 HTTPS path 方式，供应商不兼容时注入自有实现。跨供应商共库时需要使用全局唯一的桶标识。
- AccessLogProvider 列出不可变日志并逐条产出 DownloadEvent。必须验证来源、对象路径、请求 ID 和签名摘要。仅统计下载实际下发的正文，不记录完整 URL。每次 Range、重试均有独立请求 ID。日志目录不得向业务用户开放读写。
- QuotaProvider 在传入的数据库事务内执行，不能自行提交。reserve 返回可序列化的冻结来源，settle 结算首笔累计，charge_extra 追加实际用量，release 释放未使用额度。跨库扣费必须另行实现事务消息和幂等。
- DownloadRepository 可替换默认 SQLAlchemy 实现。原子保存下载凭证与冻结，按桶和请求 ID 去重。首次累计达到文件大小时结算，未达时保留冻结至宽限期结束。已释放凭证仍可补扣。日志整份处理完才打标，重放时已提交请求不重复扣费。

对账周期不保证投递延迟。日志缺失、篡改或云厂商隐藏签名参数都会影响计量，上线前需实测并保护日志存储。
