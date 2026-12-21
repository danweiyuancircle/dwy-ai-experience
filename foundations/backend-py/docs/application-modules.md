# 按应用装配 EAPI

数据库会话、当前用户、权限校验和连接池由宿主提供。模块导入不会自动创建表、挂载接口或启动任务。迁移由应用执行，按需选择模块的表，避免将整个共享 metadata 作为建表清单。

## 配置归属

| 上下文 | 声明方式 | 约束 |
|---|---|---|
| 应用启动 | 宿主 Settings 引用各模块的 Pydantic 模型 | 不在外层再声明相同字段。不同应用分别实例化 |
| 运行期配置 | 每组唯一的 Pydantic 业务模型 | 数据库只保存允许管理的配置。组键和类型由宿主注册，编辑前校验整组 |
| 请求 | FastAPI Depends | 从当前请求取得主体和事务，不放入静态设置或进程单例 |
| 协议 | 组件实现内部 | 签名拼接、密钥随机性、验证码用途隔离、存储对象键的字节限制不能由前端改写 |

配置值与管理员可见配置分开。存储凭据、验证码密钥和签名密钥不进入管理列表、前端能力接口、配置样例和日志。前端从已选应用读取公开的 password_policy 与 email_resend_after，勿重复声明默认值。

## 配置中心

在宿主迁移中注册 dwyeapi.system_config.SystemConfigItem。每个组的字段必须与所注册模型的字段同名。展示分组、标签和单位属于应用元数据，数据库种子应从业务模型生成默认值，避免维护两套校验规则。管理接口只开放显式注册的组。没有配置缓存的应用直接读写数据库。

示例由宿主传入 get_db、require_admin 和当前应用的 Redis 客户端。演示字段需要先由宿主迁移写入。

```python
from fastapi import FastAPI
from pydantic import BaseModel, ConfigDict, Field
from dwyeapi.system_config import ConfigCache, ConfigCacheConfig, create_config_router
from dwyeapi.announcements import create_public_router, create_admin_router


class SearchLimits(BaseModel):
    """这是应用自己的字段与范围。"""

    model_config = ConfigDict(extra="forbid")
    page_size: int = Field(default=20, ge=1, le=100)


def install(app: FastAPI, get_db, require_admin, redis, cache_config: ConfigCacheConfig):
    """每个 App 持有独立的依赖和缓存前缀。"""
    cache = ConfigCache(redis, cache_config)
    app.include_router(create_config_router(
        get_db=get_db, require_admin=require_admin,
        groups={"search": SearchLimits}, cache=cache,
    ))
    app.include_router(create_public_router(get_db=get_db))
    app.include_router(create_admin_router(get_db=get_db, require_admin=require_admin))
```

缓存键按应用前缀与组键隔离。使用独立的数据库或按宿主隔离会话和表。写入成功后更新缓存，写缓存失败会尝试删除旧值。ConfigCenterConfig.highlight_limit 控制摘要条数。

## 公告

宿主迁移注册 dwyeapi.announcements.Announcement。公开查询与管理路由可以独立挂载。公开路由的 get_config 可按请求返回 AnnouncementConfig，控制展示数量与等级顺序。数据库使用 EAPI 业务时区的无时区时间，生效时间包含起点，过期时间不包含终点。管理端上架与下架使用 PATCH，删除不可恢复。

## SDK 密钥

宿主迁移注册 dwyeapi.apikey.ApiKey，负责用户关联和数据访问授权。使用同一 ApiKeyConfig 实例装配 create_key_router 和 create_sdk_dependency，前者挂在自定义路径，依赖 require_owner_id 验证登录。后者只绑定 SDK 数据路由，通过 resolve_user 检查账户仍然有效。管理凭据单独授权，不能接受 SDK 密钥。

每个应用分配独立的 Redis namespace 与受隔离的数据库会话。按应用指定客户端标识、每日限额、时间容差和最近使用记录的更新间隔。请求来源应由可信代理层解析。Redis 需支持带 NX 的 EXPIRE。签名密钥只有签发时展示，服务端验签需要原始密钥，数据库、备份和运维访问均须受控。撤销后不能自助重置。使用专用短事务会话，不能与未提交的业务写入共享事务。

## 对象存储

安装 dwyeapi[storage] 后，从 dwyeapi.storage 导入 S3Config 与 S3Storage。配置由宿主从受保护的配置源构造，每个实例只绑定一个桶。使用上下文管理器释放客户端。同步文件操作应在工作线程运行。文件路径、对象前缀和访问授权由业务方决定，禁止直接把未验证的外部路径传给下载接口。
