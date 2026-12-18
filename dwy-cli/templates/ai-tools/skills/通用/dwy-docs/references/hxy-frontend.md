# 沪小游前端环境信息

## APK

### 预埋地址

| 渠道 | APK 预埋域名 |
|---|---|
| 现网正式 | https://tourepg.itv.ocn.net.cn/ocn/ |
| 现网测试 | 待确认 |

### 涉及接口

配置接口 GET accessConfig/getConfig.json

### 配置说明

getConfig.json

| 字段 | 类型 | 是否必填 | 填写说明 |
|---|---|---|---|
| status | int | 否 | 接口状态码。 |
| result | object | 是 | 包含电视网页首页地址。 |
| result.epgIndex | string | 是 | 网页入口地址 |

## 电视网页

### 启动配置

配置接口 GET /ocn/hxyepg/open/api/v2/clientconfig

| 字段 | 类型 | 是否必填 | 填写说明 |
|---|---|---|---|
| imageServer | string | 是 | 图片服务的 HTTP 或 HTTPS 地址前缀。 |
| indexCode | string | 是 | 已发布的首页栏目编码。 |
| defaultLocation | object | 是 | 附近排序和 AI 问答使用的默认位置。 |
| defaultLocation.longitude | string | 是 | 默认经度。 |
| defaultLocation.latitude | string | 是 | 默认纬度。 |
| aiServer | string | 否 | 启用 AI 问答时填写完整 HTTP 或 HTTPS 服务前缀，可带网关路径，省略接口路径。缺省或无效时跳过 AI 请求，内容浏览仍可用。 |
| ai | object | 否 | 启用 AI 问答时填写。 |
| ai.accessToken | string | 否 | 启用 AI 问答时填写服务鉴权令牌。 |
| ai.clientId | string | 否 | 启用 AI 问答时填写客户端标识。 |
| ai.model | string | 否 | 启用 AI 问答时必填，填写智能体模型编号。 |
| ai.exitTriggers | string | 否 | 多个词组用英文逗号分隔，例如「抱歉,对不起」。在 APK 内，AI 回复以任一词组开头时退出应用。留空时不触发词组退出。 |
| ttsGreeting | string | 否 | 填写后，首页加载完成时播报欢迎语。未填写或填空字符串时，不播报欢迎语。 |

### 页面路由

| 页面 | linkType | 编码与参数 |
|---|---|---|
| 首页 | / | 首页栏目来自 clientconfig.indexCode。 |
| 演出栏目 | /performance | 栏目 itemCode；可带 params。 |
| 文博展览栏目 | /exhibition | 栏目 itemCode；可带 params。 |
| 展览列表 | /exhibition-list | 栏目 itemCode；可带 params。 |
| 展览详情 | /exhibition-detail | 活动 itemCode；直达也接受 code。 |
| 景区列表 | /scenic-list | 栏目 itemCode；可带 params。 |
| 景区详情 | /scenic-detail | 景区 itemCode；直达也接受 code。旧链接 /scenic_detail 兼容。 |
| 赛事节庆 | /sports-festival | 栏目 itemCode；分类和列表条件由栏目及菜单配置提供。 |
| 非遗古镇 | /heritage-town | 栏目 itemCode。栏目 menu 区的条目分别用 /heritage-town#town、/heritage-town#workshop、/heritage-town#events、/heritage-town#heritage 配置古镇、工坊、活动、非遗项目页签。 |
| 非遗项目或活动详情 | /heritage-town-detail | 栏目内点击生成，直达使用 type=heritage 或 type=events，加 code。type=town 的旧链接转景区详情。 |
| 观光巴士 | /sightseeing-bus | 栏目 itemCode，页面同时加载线路列表。 |
| 观光巴士详情 | /bus-detail | 栏目内点击生成，直达用线路 code。 |
| 通用活动列表 | /activity-list | 栏目 itemCode；可带 params，同名筛选以目标栏目参数为准。 |
| 活动详情 | /activity-detail | 活动 itemCode；直达也接受 code。旧链接 /activity_detail 兼容。 |
| 活动专辑 | /subject-activity-list | 专辑 itemCode。 |
| 图片专辑 | /subject | 专辑 itemCode。 |
| AI 对话 | /ai-chat | 可直接打开。程序跳转或直达 URL 可通过 text 带入首条问句。 |
| 建设中 | /coming-soon | 无需编码。旧 /detail 和 /detail/:id 跳转到此页。 |

### 打包参数配置

| 变量 | 类型 | 是否必填 | 填写说明 |
|---|---|---|---|
| VITE_EPG_APP_KEY | string | 否 | EPG 签名用的应用标识。按仓库的 EPG 生产配置部署时开启验签，两项一起填写。 |
| VITE_EPG_APP_SECRET | string | 否 | EPG 签名用的密钥。服务端允许无签名请求时，两项可留空。 |

### 网页首页访问地址

ip:port/ocn/

### 接口访问

| 用途 | 前端路径 |
|---|---|
| EPG接口 | /ocn/hxyepg/xxxx<br>示例：<br>/ocn/hxyepg/open/api/v2/scenicList |
| AI 问答（SSE） | 在 aiServer 后追加接口路径，不走固定同源前缀。<br>示例：<br>{aiServer}/prod-api/ai/openai/v1/chat/completions |
