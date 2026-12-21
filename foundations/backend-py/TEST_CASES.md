# dwyeapi 测试用例清单

## 统一发行验收

- 指定整数 exp 签发令牌，核对受众、签发方和必需声明。缺少到期时间时拒绝签发。Google 使用不同的 Web aud 和原生 azp，验证错误来源、空白名单、错误受众和被篡改的签名均被拒绝。

- 在 FastAPI 0.136.1 和 CI 锁定版本下，先通过子路由注册微信通知路径，再安装通知接收器，均须拒绝重复注册。
- 认证回归覆盖 Apple 公钥轮换、会话必填声明、过期和模拟时钟滚动续期。更新锁文件后在 ci 目录执行 `uv audit --frozen`，逐项核对漏洞与归档状态。

- 执行发布工作流中的全量 pytest 命令，认证、支付、通知、设备、存储和脚本用例须全部通过，需外部环境的跳过项单列。
- 构建一个 wheel 后运行 `python scripts/check_eapi_extras.py foundations/backend-py/dist/*.whl`。每组使用全新虚拟环境，核心不安装可选 SDK，单项和组合的导入及依赖检查通过，且不能安装任何旧的 dwy-* 组件。
- 对实际安装的 wheel 执行认证会话、支付模型、通知队列、Apple、Resend 与微信事件验证。检查版本和导入来源，防止工作区源码遮蔽已发布模块。

## 下载签名与对账

`foundations/backend-py/tests/test_downloads.py` 使用本地 SQLite 及注入的 Provider。验证路径转义、有效期、拒绝越权、按请求去重、迟到补扣和超时解冻。重复扫描同一批日志不得重复计费。

> 本文件列出 eapi 核心模块和本轮 environment 机制相关的用例。providers 模块的完整用例清单暂未全量纳入。
>
> 运行命令：`cd foundations/backend-py && python -m pytest tests/ -v`

---

## periodic 固定延迟异步执行

`tests/test_periodic.py`，不依赖 ARQ 或外部服务。

| 用例 | 验证 |
| --- | --- |
| test_invalid_interval_does_not_execute_callback | 0、负数、NaN、正负无穷均拒绝且不执行业务 |
| test_first_execution_and_fixed_delay_order | 启动立即执行/先等待可选；每轮完成后等待原始 600 秒 |
| test_callback_finishes_before_waiting_or_starting_next_iteration | 业务完成前不等待、不启动下一轮 |
| test_cancelling_while_waiting_stops_the_loop | 等待期间取消任务，正常传播取消，不继续调用 |
| test_cancelling_during_callback_runs_its_cleanup | 业务期间取消传播至回调，执行 finally 清理 |
| test_unexpected_failure_stops_and_remains_available_to_host | 未预期异常停止循环，宿主可从任务句柄取回原异常 |
| test_base_import_needs_neither_tasks_extra_nor_service_configuration | 无服务配置的独立进程可导入，不加载 ARQ/任务队列模块 |

## device 模块与独立核心

`tests/test_device.py`：3 项门面测试，验证类型和函数复用同一核心、缺 extra 不影响 eapi 基础导入、无关导入错误不被掩盖。

独立核心位于 `packages/edevice-fingerprint/tests/`，不加载 eapi 的全局 fixtures，当前 74 项常规测试与 1 项显式原生验收：

| 测试文件 | 覆盖 |
| --- | --- |
| test_collector.py | 固定 HMAC 向量、namespace/timeout 边界、不可变契约、三平台规范化、元数据独立、失败语义、导入无采集副作用 |
| test_linux.py | 有界读取、路径优先级、仅缺失回退、无权限/非法/超长主文件不回退 |
| test_windows.py | 64 位注册表视图、类型与长度、权限/缺失错误、非 Windows 延迟加载 |
| test_macos.py | plist、固定参数、总超时、有界 stdout、回收进程、非零退出、错误不携带原始输出 |
| test_native.py | DWY_DEVICE_NATIVE_TEST=1 时启用，验证当前系统真实身份可读及跨进程指纹稳定，不向日志打印指纹 |

在仓库根目录运行核心常规测试：

```bash
uv run --directory foundations/backend-py/packages/edevice-fingerprint --extra dev --frozen pytest
```

macOS/Windows/Linux 原生验收在 `.github/workflows/device-fingerprint.yml` 的 Python 3.9/3.11/3.15 矩阵执行。Windows runner 不运行依赖 POSIX 匿名管道的 macOS 内部测试，该部分由 Linux/macOS runner 验证。

---

## 1. config 模块（14 个）

`tests/test_config.py`

### BaseSettings

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 缺少必填环境变量时抛出 ValueError | 未设置 DATABASE_URL / REDIS_URL / SECRET_KEY 时构造失败 |
| 2 | 设置所有必填字段后正确构造 | database_url、redis_url、secret_key 均正确赋值 |
| 3 | debug 字段已废弃 | BaseSettings() 实例无 `debug` 属性,调试开关统一走 environment |
| 4 | allowed_origins 默认为空列表 | 未设置 ALLOWED_ORIGINS 时为 `[]` |
| 5 | 从环境变量解析 allowed_origins | JSON 数组字符串正确解析为 `list[str]` |
| 6 | 子类可扩展自定义字段 | 继承 BaseSettings 后新增字段可从环境变量读取 |
| 7 | JWT 相关字段有合理默认值 | jwt_algorithm 默认 `"HS256"`，access_token_expire_minutes 默认 `30` |

### Environment（dev / prod）

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | environment 默认 prod | 未设置 ENVIRONMENT 时 `is_prod()` 为 True |
| 9 | ENVIRONMENT=dev 可切换 | 环境变量 dev 时 `is_dev()` 为 True |
| 10 | 非法值抛 ValidationError | ENVIRONMENT=staging 构造失败 |
| 11 | get_environment() 返回当前值 | 实例化 dev 后读到 "dev" |
| 12 | is_dev / is_prod 互斥 | set_current_environment 切换后状态互斥 |
| 13 | 业务子类继承后自动同步 | MySettings(BaseSettings)() 也会触发全局同步 |
| 14 | 模块初始值为 prod | 未实例化前的 fail-safe 默认值 |

---

## 2. database 模块（3 个）

`tests/test_database.py`

### DatabaseFactory

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 插入并查询记录 | 使用 SQLite 内存库，insert + select 往返一致 |
| 2 | TimestampMixin 包含时间戳列 | FakeModel 具有 `created_at` 和 `updated_at` 属性 |
| 3 | Base 是声明式基类 | Base 拥有 `metadata` 属性且包含已注册表 |

---

## 2.1 dt 模块（11 个）

`tests/test_dt.py`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | now 返回 naive | 数据库存储用中国时间,无 tzinfo |
| 2 | utc_now 返回 aware UTC | utcoffset 为 0 |
| 3 | today 与 now().date 一致 | |
| 4 | timestamp 为正 float | |
| 5 | timedelta re-export | `dt.timedelta(minutes=10)` 等价 stdlib |
| 6 | timedelta 多参数 | days + hours |
| 7 | after 为 naive 且在未来 | 约 +5 分钟 |
| 8 | before 为 naive 且在过去 | 约 -1 小时 |
| 9 | utc_after 为 aware 且在未来 | 约 +30 分钟 |
| 10 | utc_before 为 aware 且在过去 | 约 -1 天 |
| 11 | utc_after 形态可写 JWT exp | aware UTC datetime |

---

## 3. security 模块（9 个）

`tests/test_security.py`

### PasswordHashing（4 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | hash 返回 bcrypt 格式字符串 | 哈希值以 `$2b$` 开头 |
| 2 | 正确密码验证通过 | verify_password 返回 True |
| 3 | 错误密码验证失败 | verify_password 返回 False |
| 4 | 相同密码产生不同哈希 | 两次 hash 结果不相等（盐值随机） |

### JWTTokens（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 5 | 创建并解码 token | payload 中 sub、username 等字段正确还原 |
| 6 | 错误 secret 解码返回 None | 使用不同密钥解码失败，不抛异常 |
| 7 | 过期 token 返回 None | expires_minutes=-1 生成的 token 立即失效 |
| 8 | 无效 token 字符串返回 None | 非 JWT 格式字符串解码返回 None |
| 9 | create_token 不修改输入字典 | 传入的 data dict 在调用后保持不变 |

---

## 4. exceptions 模块（15 个）

`tests/test_exceptions.py`

### AppErrorHierarchy（6 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | AppError 默认 code | code 默认为 `"UNKNOWN_ERROR"` |
| 2 | AppError 自定义 code | 传入 `code="CUSTOM"` 正确赋值 |
| 3 | NotFoundError 格式化消息 | `NotFoundError("用户")` → message 为 `"用户不存在"` |
| 4 | BusinessError 自定义 code 和 message | 正确传递业务错误码和消息 |
| 5 | PermissionDeniedError 默认值 | message `"权限不足"`，code `"PERMISSION_DENIED"` |
| 6 | AuthenticationError 默认值 | message `"认证失败"`，code `"AUTHENTICATION_FAILED"` |

### ExceptionHandlers — AppError 子类（4 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 7 | NotFoundError → 404 | 响应体符合 ApiResponse 信封（code/message/data=null/timestamp） |
| 8 | BusinessError → 422 | 响应体符合 ApiResponse 信封，code 为业务错误码 |
| 9 | PermissionDeniedError → 403 | HTTP 状态码正确映射，code=PERMISSION_DENIED |
| 10 | AuthenticationError → 401 | HTTP 状态码正确映射，code=AUTHENTICATION_FAILED |

### ExceptionHandlers — 框架异常（5 个,0.7.0 新增）

| # | 用例 | 测试要点 |
|---|------|---------|
| 11 | RequestValidationError → 422 + 结构化 errors | code=`VALIDATION_ERROR`,message=`请求参数校验失败`,data.errors 为 `[{field, message}]` 列表 |
| 12 | HTTPException → 透传状态码 + headers | 418 响应码,`code=HTTP_418`,响应头 `X-Test: yes` 透传 |
| 13 | HTTPException OAuth2 `WWW-Authenticate` 保留 | 401 响应头 `WWW-Authenticate: Bearer` 不丢失 |
| 14 | 未捕获 Exception dev 模式含详情 | ENVIRONMENT=dev 时 message 含 `str(exc)`(如 KeyError 字段名),便于调试 |
| 15 | 未捕获 Exception prod 模式脱敏 | ENVIRONMENT=prod 时 message 固定 `服务器内部错误`,内部信息(字段名等)不泄露 |

---

## 5. response 模块（13 个）

`tests/test_response.py`

### ApiResponseOk（5 个）— `ApiResponse.ok(data)`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 默认 code 和 message | code="SUCCESS"、message="success"、timestamp 为 int |
| 2 | 自定义 message | 传入 message="created" 正确覆盖，code 仍为 SUCCESS |
| 3 | data 可为 None | 不传 data 时 data=None |
| 4 | data 为 Pydantic 模型 | model_dump 正确序列化嵌套数据 |
| 5 | 序列化结构 | 字段集合为 {code, message, data, timestamp} |

### ApiResponsePage（4 个）— `ApiResponse.page(items, total, page, page_size)`

| # | 用例 | 测试要点 |
|---|------|---------|
| 6 | 分页结构 | data 为 PageData 实例，items/total/page/page_size 正确赋值 |
| 7 | 分页序列化 | model_dump 输出 {items, total, page, page_size} 四字段 |
| 8 | 空分页 | items=[]、total=0 合法 |
| 9 | 自定义 message | 分页响应可携带自定义提示信息 |

### ApiResponseDirectConstruction（2 个）— 错误态直接实例化

| # | 用例 | 测试要点 |
|---|------|---------|
| 10 | 自定义 code 构造 | code="NOT_FOUND"、data=None，供 handler 使用 |
| 11 | 错误响应序列化 | 输出 {code, message, data: null, timestamp} |

### PageData（2 个）— 独立使用

| # | 用例 | 测试要点 |
|---|------|---------|
| 12 | 独立实例化 | PageData[Item] 泛型实例化正确 |
| 13 | from_attributes | `model_validate` 可从对象属性构造 |

---

## 6. pagination 模块（8 个）

`tests/test_pagination.py`

### paginate（4 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 第 1 页 | offset=0, limit=20 |
| 2 | 第 3 页 | offset=20, limit=10 |
| 3 | page=0 视为第 1 页 | 边界保护，offset 不为负 |
| 4 | page 为负数视为第 1 页 | 边界保护，offset=0 |

### PaginationParams（4 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 5 | 默认值 | page=1, page_size=20 |
| 6 | 自定义值 | page=3, page_size=50 正确赋值 |
| 7 | page 最小值为 1 | page=0 时抛出 ValueError |
| 8 | page_size 最大值为 100 | page_size=101 时抛出 ValueError |

---

## 7. cache 模块（3 个）

`tests/test_cache.py`

### CacheConfiguration

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 未 configure 时 get_redis 抛出 RuntimeError | 错误消息匹配 "not configured" |
| 2 | configure 正确设置 URL | 内部 `_redis_url` 被赋值 |
| 3 | 未连接时 close_redis 安全无异常 | `_redis=None` 时调用不报错 |

---

## 8. dependencies 模块（2 个）

`tests/test_dependencies.py`

### GetDb

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 通过依赖注入创建并查询记录 | POST 创建 → GET 查询，数据一致 |
| 2 | 查询不存在的记录返回 not found | GET 不存在的 ID 返回 `{"error": "not found"}` |

---

## 9. tasks 模块（42 个）

`tests/test_tasks.py`

### TaskModel（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | Task 自动生成 ID | id 以 `task_` 开头，长度 37 |
| 2 | 默认状态为 PENDING | 新建 Task status = "pending" |
| 3 | 默认进度为 0 | 新建 Task progress = 0 |
| 4 | 默认 result 为 None | 新建 Task result is None |
| 5 | params 作为 JSON 存储 | dict 存入后正确取出 |

### TaskStatus（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 6 | 状态枚举值 | pending/running/success/failed/canceled 均存在 |
| 7 | StrEnum 兼容字符串 | 可用于 f-string 拼接 |

### Schemas（3 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | TaskCreate 校验有效输入 | task_type 和 params 正确赋值 |
| 8a | TaskCreate 拒绝空 task_type | ValidationError |
| 8b | TaskCreate 拒绝超长 task_type | 超过 50 字符 ValidationError |
| 8c | TaskCreate 拒绝过多 params 键 | 超过 50 键 ValidationError |
| 9 | TaskResponse 从 ORM 对象构造 | model_validate 成功，字段映射正确 |
| 10 | TaskListResponse 结构 | items 列表 + total 计数 |

### Service — create_task（3 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 11 | 创建任务返回带 ID 的 Task | id 以 `task_` 开头，status = PENDING |
| 12 | 创建的任务持久化到数据库 | 可通过 select 查到 |
| 13 | 创建的任务有初始日志 | logs 包含"任务已创建" |

### Service — get_task（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 14 | 查询已存在的任务 | 返回正确的 Task 对象 |
| 15 | 查询不存在的任务返回 None | 未找到时返回 None |

### Service — list_tasks（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 16 | 空列表 | 无任务时返回 ([], 0) |
| 17 | 返回所有任务 | 3 个任务全部返回 |
| 18 | 分页 | page=1, page_size=2 返回 2 条，total=5 |
| 19 | 按 status 筛选 | 只返回 RUNNING 状态的任务 |
| 20 | 按 task_type 筛选 | 只返回指定类型的任务 |

### Service — update_task_status（3 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 21 | 更新状态 | status 正确变更 |
| 22 | 更新状态同时设置 result | status 和 result 同时更新 |
| 23 | 更新不存在的任务无异常 | 静默忽略 |

### Service — update_task_progress（3 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 24 | 更新进度 | progress 正确设置 |
| 25 | 进度上限 100 | 传入 150 被截断为 100 |
| 26 | 进度下限 0 | 传入 -10 被截断为 0 |

### Service — append_task_log（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 27 | 追加日志 | logs 包含消息内容 |
| 28 | 多条日志按序保留 | first 在 second 之前 |

### ETaskRegistry（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 29 | 注册并获取 | register 后 get 返回同一函数 |
| 30 | 获取未注册类型返回 None | get("nonexistent") = None |
| 31 | 列出所有类型 | list_types 返回排序列表 |
| 32 | has 检查 | has("exists") = True, has("nope") = False |
| 33 | 重复注册抛出 ValueError | 同一 task_type 注册两次报错 |

### Pool（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 34 | 解析标准 redis URL | host、port、database 正确 |
| 35 | 解析带密码的 URL | password 正确提取 |
| 36 | 解析最小 URL 使用默认值 | host=localhost, port=6379, db=0 |
| 37 | 未 configure 时 get_redis_settings 抛出 RuntimeError | 错误消息匹配 "not configured" |
| 38 | configure 存储设置 | get_redis_settings 返回正确的 host/port/db |

### WorkerFactory（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 39 | 生成 WorkerSettings 类 | 包含 functions、max_jobs、job_timeout、redis_settings 属性 |
| 40 | 使用自定义 task_* 配置 | TASK_MAX_JOBS=10 → max_jobs=10 |

### Config 集成（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 41 | task_* 字段有默认值 | task_max_jobs=5, task_job_timeout=3600, task_failure_ttl=86400 |
| 42 | task_* 字段可从环境变量覆盖 | 设置 TASK_MAX_JOBS=8 后读取到 8 |

---

## 10. masking 模块（63 个）

`tests/test_masking.py`

### mask_phone（7 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 标准手机号 | `13812345678` → `138****5678` |
| 2 | 另一个手机号 | `15099998888` → `150****8888` |
| 3 | 空字符串 | 原样返回 |
| 4 | 长度不足 | 原样返回 |
| 5 | 长度过长 | 原样返回 |
| 6 | 非数字 | 原样返回 |
| 7 | 带国际区号 | 原样返回 |

### mask_email（8 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | 标准邮箱 | `zhangsan@gmail.com` → `z***n@gmail.com` |
| 9 | 单字符用户名 | `a@example.com` 原样返回 |
| 10 | 空字符串 | 原样返回 |
| 11 | 无 @ 符号 | 原样返回 |
| 12 | 多个 @ 符号 | 原样返回 |
| 13 | 两位用户名 | `ab@qq.com` → `a***b@qq.com` |
| 13a | 长用户名 | `longusername@qq.com` → `l***e@qq.com` |
| 13b | 已脱敏再打一次 | `z***n@gmail.com` 不变 |

### mask_id_card（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 14 | 标准 18 位 | `420123199001011234` → `420***********1234` |
| 15 | 末位 X | `42012319900101123X` → `420***********123X` |
| 16 | 空字符串 | 原样返回 |
| 17 | 长度不对 | 原样返回 |
| 18 | 非身份证格式 | 原样返回 |

### mask_bank_card（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 19 | 16 位卡号 | 前 4 + `*` 补齐 + 后 4 |
| 20 | 19 位卡号 | 前 4 + `*` 补齐 + 后 4 |
| 21 | 空字符串 | 原样返回 |
| 22 | 长度不足 | 原样返回 |
| 23 | 非数字 | 原样返回 |

### mask_name（7 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 24 | 两字姓名 | `张三` → `张*` |
| 25 | 三字姓名 | `张三明` → `张*明` |
| 26 | 四字姓名 | `欧阳三明` → `欧**明` |
| 27 | 单字 | 原样返回 |
| 28 | 空字符串 | 原样返回 |
| 29 | 英文两字 | `AB` → `A*` |
| 30 | 英文长名 | `Alice` → `A***e` |

### mask_address（9 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 31 | 完整省市区 | 匹配到区后 + `****` |
| 32 | 省市区（深圳） | 匹配到区后 + `****` |
| 33 | 直辖市 | `北京市朝阳区` + `****` |
| 34 | 自治区 | 匹配到区后 + `****` |
| 35 | 含镇 | 匹配到镇后 + `****` |
| 36 | 不匹配长地址 | 保留前 6 字符 + `****` |
| 37 | 不匹配短地址 | 原样返回 |
| 38 | 空字符串 | 原样返回 |
| 39 | 含县 | 匹配到县后 + `****` |

### mask_ip（6 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 40 | 标准 IPv4 | `192.168.1.100` → `192.168.1.*` |
| 41 | 简单 IP | `10.0.0.1` → `10.0.0.*` |
| 42 | 空字符串 | 原样返回 |
| 43 | 非 IP | 原样返回 |
| 44 | IPv6 | 原样返回 |
| 45 | 不完整 IP | 原样返回 |

### mask_license_plate（6 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 46 | 标准车牌 | `浙A12345` → `浙A***5` |
| 47 | 新能源车牌 | `浙AD12345` → `浙A***5` |
| 48 | 另一个车牌 | `京B88888` → `京B***8` |
| 49 | 空字符串 | 原样返回 |
| 50 | 太短 | 原样返回 |
| 51 | 非车牌 | 原样返回 |

### mask_text（10 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 52 | 默认参数 | `abcdef` → `a****f` |
| 53 | 自定义 start/end | `1234567890` → `12*****890` |
| 54 | 自定义 mask_char | `#` 替换 |
| 55 | 空字符串 | 原样返回 |
| 56 | 单字符 | 原样返回 |
| 57 | 两字符默认 | 原样返回 |
| 58 | start+end 超过长度 | 原样返回 |
| 59 | start+end 等于长度 | 原样返回 |
| 60 | start 为 0 | 不保留头部 |
| 61 | end 为 0 | 不保留尾部 |

---

## 10.1 email 模块（18 个）

`tests/test_email.py`

Gmail plus / 点号 / googlemail 折成同一收件箱；其它域名只做大小写折叠。注册查重必须走 `canonicalize_email`。
注册 / 换绑另走 `require_common_email_domain`：常见个人域白名单，默认放行美国 `.edu` 与 `*.edu.cn`，企业域靠 `extra_allow`。

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | test_strips_gmail_plus_and_dots | plus、点、googlemail 折成 `local@gmail.com` |
| 2 | test_other_domains_only_lower | iCloud / example 保留 + 与点，只转小写 |
| 3 | test_missing_at_returns_stripped_lower | 无 @ 不抛，strip + lower |
| 4 | test_detects_gmail_variants | plus / 点 / googlemail 为折叠；仅大小写不算 |
| 5 | test_allows_common_consumer_domains | qq / 163 / gmail / outlook / icloud / proton / googlemail 放行 |
| 6 | test_rejects_disposable_and_unknown_domains | uberip / 2925 / mail.tm / example / mail.qq.com 拒绝 |
| 7 | test_allows_edu_cn_by_default | `*.edu.cn` 默认放行；开关可关 |
| 8 | test_allows_us_edu_by_default | `columbia.edu` / `mail.mit.edu` 默认放行；开关可关 |
| 9 | test_rejects_fake_edu_cctld | `edu.kg` / `edu.pl` / `edu.co` 拒绝 |
| 10 | test_extra_allow_is_case_insensitive | 企业域 `chances.com.cn` 靠 extra_allow |
| 11 | test_missing_at_is_not_common | 无 @ 视为不在白名单 |
| 12 | test_returns_canonical_email | require 成功返回规范化地址 |
| 13 | test_raises_business_error_without_echoing_domain | `EMAIL_DOMAIN_NOT_ALLOWED`，消息不回显域名 |

`tests/providers/test_email_base.py` 追加：

| # | 用例 | 测试要点 |
|---|------|---------|
| 14 | test_gmail_aliases_share_redis_key | 发码 Redis key 用规范化邮箱；另一 plus 可验码 |
| 15 | test_send_code_delivers_to_original_address | `_send` 仍用用户输入地址 |
| 16 | test_send_code_rejects_uncommon_domain_before_send | uberip 抛 `EMAIL_DOMAIN_NOT_ALLOWED`，不发信不写 Redis |
| 17 | test_send_code_allows_common_domain | qq 默认可发码 |
| 18 | test_send_code_extra_allow_and_disable | extra_allow 放行企业域；`.edu` 可发；`edu.kg` 拒绝；开关关闭后任意域可发 |

---

## 11. logger 模块（12 个）

`tests/test_logger.py`

### ConfigureConsole（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 仅控制台不生成文件 | `log_dir=None` 时 tmp 目录仍为空 |
| 2 | 控制台写入 stderr | `capsys` 能捕获到日志内容 |

### ConfigureFile（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 3 | 生成按日期命名文件 | `app_YYYY-MM-DD.log` 存在,内容包含写入的消息 |
| 4 | 按大小触发轮转 | `max_bytes=1024` 条件下产生 ≥2 个文件 |

### GetLogger（6 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 5 | 绑定 module 字段 | `get_logger("user_service")` 日志包含 `user_service` |
| 6 | 无名调用返回默认 logger | 返回非 None 对象 |
| 7 | 返回值是 facade 不是 loguru | `type(log)` 为 `dwyeapi.logger.ELogger`，模块名不含 `loguru` |
| 8 | facade 支持 `%s` 位置参数格式化 | `info("a=%s b=%s", 1, 2)` 写入 `a=1 b=2`，原文不含 `%s` |
| 9 | facade 无 args 时保留原文 | 消息含 `{}` / `%%` 等字符时不做格式化，原样写入 |
| 10 | facade 支持 `exc_info=True` 记录堆栈 | 在 except 块中 `error("...", exc_info=True)` 写入 traceback |

### InterceptStdlib（1 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 11 | stdlib 日志进入文件 | `logging.getLogger("x").info(...)` 写入 eapi logger 的文件 |

### CloseAndReconfigure（1 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 12 | close 后可重新 configure | 再次配置后日志写入正常 |

---

## 12. health 模块（7 个,0.7.0 新增）

`tests/test_health.py`

### HealthRouter（5 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 默认 `/health` 路径返回 alive | 200,`code=SUCCESS`,data `{service, version, status:"alive"}` 正确 |
| 2 | 自定义 `path="/api/healthz"` | 新路径 200,旧 `/health` 404 |
| 3 | `include_in_schema=False` 隐藏于 OpenAPI | `GET /openapi.json` 的 `paths` 不含该路径 |
| 4 | 默认 `include_in_schema=True` 暴露于 OpenAPI | OpenAPI `paths` 含 `/health` |
| 5 | 响应信封形状 | 字段集合 `{code, message, data, timestamp}`,data 子字段 `{service, version, status}` |

### 参数化回显（2 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 6 | `svc-a / 0.0.1` 组合回显 | data.service / data.version 与入参一致 |
| 7 | `svc-b / 10.20.30` 组合回显 | data.service / data.version 与入参一致 |

> 注:`create_health_router` 内部不调用任何数据库 / Redis / 外部服务,"只探活不探依赖"的设计通过代码审查即可验证,未单独写验证依赖缺席的测试。

---

## 13. providers email factory（14 个,位于 `tests/providers/test_email_factory.py`）

内置 resend + 自定义注册机制相关用例:

| # | 类 | 用例 | 测试要点 |
|---|----|------|---------|
| 1 | TestResendBuiltin | test_resend_requires_api_key | provider=resend 缺 api_key → ValueError |
| 2 | TestResendBuiltin | test_resend_with_api_key_constructs | 返回 EResendEmailProvider 实例(dev extra 必装 resend) |
| 2a | TestResendBuiltin | test_resend_resolves_from_same_registry | 构造后 `resend` 在同一 `_REGISTRY` |
| 2b | TestResendBuiltin | test_cleared_registry_reseeds_resend | clear 注册表后仍能懒加载 resend |
| 2c | TestResendBuiltin | test_resend_forwards_domain_policy | extra_allow / 开关从 EmailSettings 传入 provider |
| 3 | TestCustomRegistration | test_register_and_resolve | 注册自定义 provider 后,工厂能解析返回该实例 |
| 4 | TestCustomRegistration | test_register_builtin_name_raises | 用 'resend' 注册抛 ValueError |
| 5 | TestCustomRegistration | test_register_empty_name_raises | 空字符串名注册抛 ValueError |
| 6 | TestCustomRegistration | test_register_duplicate_overrides | 同名重复注册允许覆盖,后注册生效 |
| 7 | TestCustomRegistration | test_unknown_provider_raises | 未注册名调用工厂抛 ValueError |
| 8 | TestCustomRegistration | test_factory_receives_full_settings | 注册的工厂能拿到完整 EmailSettings(common 字段透传) |
| 9 | TestEmailDomainSettings | test_extra_allow_domain_list_splits_and_strips | 逗号分隔 + 去空白；默认 require/edu_cn 为 True |
| 10 | TestEmailDomainSettings | test_extra_allow_rejects_oversized_segment | 单段 >253 字符校验失败 |

`tests/providers/test_email_base.py` 验证基类 Redis 验证码 + 模板逻辑。Gmail 别名共用 Redis key 的用例见 10.1。

`tests/providers/test_email_resend_import.py`:

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | test_missing_resend_package_raises_friendly_error | mock 缺包 → ImportError 提示 `dwyeapi[email-resend]` |
| 2 | test_send_code_calls_resend_async_api | mock `send_async`,断言 from/to/subject/html/text;信封用原地址 |
| 3 | test_send_failure_returns_false_and_skips_redis | SDK 失败不写 Redis key |

中英文模板新增 8 项，完整清单位于 `tests/providers/TEST_CASES.md`。省略语言默认英文；显式 `language="zh"` 保留中文。

---

## 回测检查清单

```bash
# 1. 全量测试
cd foundations/backend-py && python -m pytest tests/ -v

# 2. 期望结果
# 全部 passed(SMS 模块已删除,仅保留 email + 其余基础设施模块)

# 3. 单模块测试（调试用）
python -m pytest tests/test_config.py -v
python -m pytest tests/test_database.py -v
python -m pytest tests/test_security.py -v
python -m pytest tests/test_exceptions.py -v
python -m pytest tests/test_response.py -v
python -m pytest tests/test_pagination.py -v
python -m pytest tests/test_cache.py -v
python -m pytest tests/test_dependencies.py -v
python -m pytest tests/test_tasks.py -v
python -m pytest tests/test_masking.py -v
python -m pytest tests/test_email.py -v
python -m pytest tests/test_logger.py -v
python -m pytest tests/test_health.py -v
```

## Application identity (`tests/test_identity.py`)

- `test_principal_is_strict_and_immutable`: canonical application/user/session/device identity rejects coerced UUIDs and mutation.
- `test_identity_dependency_rejects_wrong_app_and_malformed_credentials`: explicitly bound Bearer verification rejects missing, malformed, oversized and foreign-app credentials.

## 通用认证运行时（2026-10-22）

- `foundations/backend-py/tests/test_auth_runtime.py`：真实 SQLite/HTTP 邮箱闭环、应用资料与权限、可选匿名、凭据不回显、160KiB 总限制与 128KiB 准入证明、投递失败、Google 与通用 Provider 登录、绑定/解绑二次认证与请求 IP、用户名共享密码、改密撤销、应用非 JWT 会话、宿主 Authorization 上限；新增原子注册/登录准入、当前账号邮箱更新、登录入口列表及旧会话撤销。
- `foundations/backend-py/tests/test_auth_apple.py`：Apple 专用登录与绑定保持原信封；准入材料转发；限用途管理挑战要求当前会话，Apple-only 重新认证走专用授权服务；错误及请求超限不回显凭据。
- `packages/eauth/tests/test_runtime.py`：23 项（含参数化），业务用户适配、app_id 隔离、方法禁用、challenge/证明用途与单次核销、凭据版本失效、外部身份显式关联与最后身份保护、注销同库回滚、Provider 保留名、PostgreSQL 表名长度预算。
- `packages/eauth/tests/test_session_backend.py`：默认 JWT 真实 SQLite，claims/期限/跨应用、refresh CAS/重放撤销、事务回滚、64 字符 Provider、4096 次轮换资源上限。PostgreSQL 场景仅在 `APP_CLOUD_TEST_POSTGRES_URL` 配置时运行。
- `packages/eauth/tests/test_lifecycle.py`：legacy Google-only 三表实际登录、轮换、注销、重建账号兼容；不对已有产品隐式增加邮箱迁移。
- 独立 wheel：core 在无 EAPI/FastAPI 环境真实异步 SQLite 操作；聚合 `dwyeapi[auth]` 自动解析 email/Resend 依赖。安装测试必须使用本轮产物，禁止旧同版本缓存替代。
