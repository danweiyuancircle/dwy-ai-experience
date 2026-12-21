# dwyeapi[apple]

Apple 通知集成：购买通知验签与文案、App Store Connect 审核事件、评论监控、经营日报和周报。通知投递统一使用 `dwyeapi[notify]`；本包不处理应用账户与权益。

## 按需安装

```bash
pip install 'dwyeapi[apple]==0.16.0'
```

`iap` 安装 Apple Server SDK；`asc`、`reviews`、`analytics` 分别安装现有 ASC HTTP/JWT/加密依赖。只使用审核、评论或报表时不需要 Apple Server SDK，也不需要 Resend。

## 模块入口

- `dwyeapi.notify.apple.apple`：已验签通知与交易模型、购买文案。
- `dwyeapi.notify.apple.config`：`AppleNotifyConfig`、各 Apple 来源配置。
- `dwyeapi.notify.apple.fastapi`：`install_apple_notifications`、`AppleNotifySinks`、`AppleNotifyRuntime`。
- `dwyeapi.notify.apple.analytics`：官方报表客户端、快照、存储与 monitor。
- `dwyeapi.notify.apple.reviews`：评论客户端、存储与 monitor。
- `dwyeapi.notify.apple.ratings`：公开 Lookup 评分采集、独立每日调度、日周月变化与持久日报。

配置由宿主显式注入，本包不读取环境变量、不建数据库、不执行迁移。数据库会话、表和生命周期由宿主管理，已有队列表名、来源标识与目标指纹保持兼容。

`apple_original_platform(client, verify, transaction_id)` 使用 Apple 官方客户端查询 App 交易，并通过宿主提供的异步验签函数验证签名后返回平台。调用方负责超时和错误处理；可将结果传入 `VerifiedAppleNotification.original_platform` 显示。该平台表示首次获取 App 的平台，不能用于判断本次内购的设备，iOS 也不区分 iPhone 与 iPad。

## 购买通知图标（0.1.7）

`dwyeapi.notify.apple.apple.apple_notification_appearance(notice)` 接收已验签通知，返回五类默认展示：订阅购买、订阅续订、买断购买、退款通知、内购动态。商品类型来自 `AppleTransactionDetails.product_type`（官方 Apple `type`）；不按商品名或有效期猜测。

`DID_RENEW`（无 subtype 或 `BILLING_RECOVERY`）在满足下述生产付费交易条件时显示“订阅续订”，使用独立的 Lucide `refresh-cw` 图标，沿用订阅购买的绿色底、白色线框和尺寸规格。首次订阅、重新订阅和立即升级继续显示“订阅购买”。续订图标固定引用素材提交 `d6c1b5145ee0a3a13e0a919463d56a0a1469100d` 下的 `assets/notification-icons/renewal.png`。

购买要求生产环境、本人购买、金额大于零、交易编号／购买时间／币种齐全且未撤销，并且通知确实表达购买、续费或立即升级。非消耗型 `ONE_TIME_CHARGE` 才作为买断；共享、免费、Sandbox、缺字段、未知类型和普通状态更新使用通用图标。生产 `REFUND` 使用退款图标，申请／驳回／撤销退款仍为动态。购买不代表银行到账，退款保留正文中的原交易金额与归属。

默认 router 已将展示放进 `NotificationEvent.appearance`，配合 `dwyeapi[notify]==0.16.0` 的 relay 或 SQLAlchemy 队列传递并保存快照。宿主自有队列可直接调用该函数，把结果传给 `deliver_notifications(..., appearance=...)`；显式应用／URL 展示仍优先，重试沿用已有快照。

订阅和退款 SVG／256px PNG／Lucide 许可继续随 wheel 放在 `dwyeapi.notify.foundations/apple/assets`，作为历史兼容快照。自 `0.1.9` 起，全部默认头像统一引用仓库根 `assets/notification-icons/` 的固定公开提交；分类规则和应用显式覆盖保持不变。

## 经营统计日期

经营日报、周报和月报按应用独立发送，每条消息逐行展示该应用的数据。每日经营和下载使用 UTC 日期，历史销售使用太平洋日期。以下为示意数据。

```text
**【Apple 经营日报】**
统计日：2026-12-01（经营 UTC，销售累计 PT）
ADBox
累计买断：171 笔
累计付费订阅：89 人（月付 70，年付 19）
当前有效付费订阅：28 份（月付 23，年付 5）
首次下载：42（累计 5000 次，较上周同日 +5.0%）
```

下载地区和收益地区各展示 Top 5，获客来源展示 Top 3，每个非空榜单各占一行。评分注明采集日期，每个地区各占一行。超过消息长度时分段保留各应用数据。经营周报、月报和收入报表沿用同一行汇总 Apple 累计的格式。

「下载至付费转化率」链接打开对应应用的 App Store Connect 页面。在 Analytics → Monetization → Cohorts → Cohort Analysis 中选择 Download to Paid 和 Rates，按下载日期群组及 D1、D7 等观察窗口查看 Apple 的官方百分比。[Apple 群组分析说明](https://developer.apple.com/help/app-store-connect-analytics/monetization/cohorts/)

历史付费订阅包括已到期的订阅者，每个 Apple 订阅者标识按最近一次实际付费的标准套餐周期归类。当前有效付费按统计日仍在付费期内的订阅份数统计，包含付费优惠。两个指标均在周期可完整核对时显示月付、年付及实际存在的其他周期。日报中的首次下载、曝光、产品页访问与上周同日同口径数值比较，重新下载显示次数差。

首次下载和重新下载取自 App Downloads Standard。曝光和产品页访问取自 App Store Discovery and Engagement Standard 的事件次数。四项历史累计均按 UTC 事件日从应用上架统计至报告期末。宿主需迁移 `build_analytics_tables` 定义的历史表，并通过 App Store Connect API 为应用请求一次 `ONE_TIME_SNAPSHOT`，以取得已过保留期的数据。采集器继续读取 `ONGOING` 实例，按报表归档 Apple 的按日汇总。完整历史可核验后才展示相应累计值。

Apple 下载报表通常在两天内定稿，曝光和产品页访问报表通常在三天内定稿。累计覆盖早于经营统计日时，通知标明该指标实际累计到哪一天。

在账号的 `AppleAnalyticsConfig.vendor_number` 填入 App Store Connect 的 Vendor Number，并为需要官方销售统计的应用设置 `AnalyticsApp.sales_history`：

```python
from datetime import date

from dwyeapi.notify.apple.analytics import AnalyticsApp, SalesHistoryConfig

app = AnalyticsApp(
    name="示例应用",
    sales_history=SalesHistoryConfig(
        start_date=date(2026, 3, 1),
        buyout_product_ids=("example.lifetime",),
        subscription_start_date=date(2026, 5, 10),
    ),
)
```

`start_date` 填写应用开始销售的太平洋日期，`subscription_start_date` 填写订阅开始销售的太平洋日期。买断按配置的商品 SKU 汇总付费销售笔数；无买断时传空元组。付费订阅人数按应用内付费订阅者标识去重；未配置订阅起点时省略此项。历史报表不足时省略受影响的指标，日报省略缺项，其他报表在两项都缺失时显示「暂无可用数据」，已确认的零值照常显示。同轮相同应用和期末只采集一次，再次预览会重新向 Apple 读取。

`install_analytics_monitor(..., paid_users=...)` 可接入宿主记录的 Apple 账号统计。异步回调 `paid_users(app_id: str, end: date)` 按应用和 UTC 统计期末（含当日）返回 `dwyeapi.notify.apple.analytics.PaidUserSummary`。日报列在对应应用下，周报、月报及独立收入周报和月报在顶部逐应用展示。

- `current=(买断, 仅订阅)` 表示期末仍持有权益的账号数。宿主按账号去重，两类互斥，报告展示总数和明细。旧回调返回的二元组沿用此口径。
- `cumulative=(买断, 订阅)` 表示截至期末，宿主曾记录的两类付费账号数。每类分别去重，同一账号可同时计入两类，报告分项展示。例如 `PaidUserSummary(cumulative=(0, None))` 只显示累计买断 0 人。

两个字段均可省略。回调返回 `None` 表示该应用没有可提供的统计，单个来源异常或超过 5 秒时也省略该应用人数。

安装评分回调后，宿主可通过 `await runtime.monitor.business_report_parts(now, boundary, target, period, {app_id: application})` 预览单个应用的经营日报或周报，和定时发送使用同一正文。传入当前时间、当天发送边界（相同时区）、UTC 期末日期及 `daily` 或 `weekly`。预览读取快照和评分。启用 `sales_history` 的应用直接读取官方销售报表，其余应用读取宿主统计回调。方法返回消息分段列表，数据尚在等待期时返回 `None`，空应用返回空列表。

每个 `AppleAnalyticsConfig.apps` 条目可设置 `daily_report_enabled: false`：该应用仍按原计划静默采集并保存快照，只在指定时区的周一发送经营周报，不发送日报。默认 `true` 保持日报加周报，评分日报是独立配置，不受此开关影响。

设置 `AppleAnalyticsConfig.revenue_reports_enabled: true` 可在同一通知目标接收收入周报和自然月经营报表。按 UTC 周一至周日及自然月统计，分别从 Apple 周五及次月 5 日发布的购买报表读取退款前销售额、客户退款额和开发者预估净收益（USD）。各应用独立展示可比较的上期变化。某应用的金额未到时，该应用最多等待两个额外统计日，随后标记缺项。预估净收益采用 Apple 已计入退款、税费和佣金的口径。

默认北京时间 `Asia/Shanghai` 每天 08:30，内部固定查询统计时区日期的前两天，例如 30 日查询 28 日、31 日查询 29 日。Apple 报表生成存在延迟，因此不暴露 `lag_days` 配置。周一附加截至前两天的连续七天周报。日报和周报展示有值的指标与地区 Top 5、来源 Top 3，保留真实零值。快照保留原始可用性状态，历史日报按既有投递计划处理。

有效订阅包含有效付费计划、付费优惠和免费试用。周报另列账单异常。开启和关闭自动续费的数量来自同一批有效订阅的 `Auto-Renew Status`，仅在这些订阅的续费状态齐全时展示。周报取期末快照。

## 名称与头像

在各 Apple 应用配置中设置可选 `notification_name` 可指定统一简称，默认取应用的 `name`。新通知的默认发送者由应用名和场景组成，例如 `Adbox 经营日报报表`、`Adbox 订阅续订`、`Adbox 应用审核`、`Adbox 构建状态` 和 `Adbox 商店评论`。显式通知配置仍可覆盖默认展示。自有内购队列可在调用 `apple_notification_appearance` 时传入 `app_name`。

Logo 使用 GitHub 固定资产提交 `8c86735ec6bcfeee24f101fdccbc900b9d7bc2dd` 下的 `assets/notification-icons/`，续订图标使用上述独立固定提交，无需应用部署图片服务。素材规格、用途和 Lucide 许可见仓库根 `assets/notification-icons/README.md`。升级只影响新通知的默认头像，已持久化的投递快照继续使用原地址。

## 每日评分日报

从 `0.1.5` 起提供 `ratings` extra，仅使用现有固定版本 HTTPX；旧版 `0.1.4` 不包含该入口。开发时也可从仓库根安装源码：

```bash
pip install './foundations/backend-py/packages/eapple-notify[ratings]'
```

宿主提供会话工厂、通知发送器和迁移，库不读取 `.env`、不创建数据库，不需要 Apple 账号或私钥：

```python
from dwyeapi.notify.apple.ratings import (
    AppleRatingsConfig,
    RatingApp,
    build_rating_tables,
    install_rating_monitor,
)


def configure_ratings(app, sessions, metadata, sender):
    """宿主须先通过自身迁移创建 tables 对应的表，再启动应用。"""
    config = AppleRatingsConfig(
        apps={"1234567890": RatingApp(name="Demo")},
        territories=("cn", "us"),
        timezone="Asia/Shanghai",
        send_hour=8,
        send_minute=30,
        retention_days=90,
    )
    tables = build_rating_tables(metadata)
    return install_rating_monitor(app, config, sessions, tables, sender=sender)
```

也可配置 `notifications` 使用 `dwyeapi[notify]` 的已有目标。默认展示名称为“评分日报”。运行时位于 `app.state.dwy_rating_monitor`，公开 `monitor.run_once()` 与 `queue.process_pending()`；可注入 `client`、`sender` 和 `clock` 离线运行。采集器协议为 `async get_rating(app_id, territory) -> AppleRating(count=..., average=...)`，预期采集失败抛 `RatingCollectionError`；外部客户端由宿主关闭。

默认表为 `app_store_ratings_state`、`app_store_ratings_snapshots`、`app_store_ratings_deliveries`；`build_rating_tables(metadata, prefix=...)` 支持同库独立监控器。三表必须在同一数据库，保证有效租约下快照与 outbox 原子提交。独立评分每日按应用发送，长文按 2000 UTF-16 单位分段。宿主可传异步 `collect_only_app_ids` 回调指定由经营日报展示评分的应用，仍会为它们采集评分。

读取地址为 `https://itunes.apple.com/lookup?id=1234567890&country=cn`，只使用 `userRatingCount` 与 `averageUserRating` 全版本字段。日/周基准分别为昨天和七天前，月基准为上月同日（月末截断）；按时区隔离历史，不跨地区相加。均分保留原始返回精度，展示累计均分之差；不足展示精度的非零变化明确标记，不伪造新增评分平均分。

缺失历史、基准日失败和当前采集失败分别展示；零值只来自有效零评分响应。当日采集失败也定稿日报，同日不再拉取；发送失败仅重试已生成内容。停机只采集当前已到期日期，不补造历史。历史默认保留 90 天，最少 32 天；切换时区不改写旧快照，已经生成的旧时区日报仍可投递。发送成功但本地确认前中断可能重复发送，不承诺严格一次投递。公开聚合数包含仅打星和文字评价附带的星级，无法识别逐条无文字评分。

每份日报的全部分段同时固定保存应用 ID 名单。投递前若发现其中任一应用已从当前配置撤销，整份日报标记为 `suppressed` 并清空内容，不重算或发送其中部分内容；完整停用后重新启用子集也执行此检查。只调整时区而未撤销应用时，旧时区待发日报仍正常投递。

采集跨过配置时区的午夜时，停止后续地区请求，整轮定稿为“采集跨日，本轮数据不可用”，包括丢弃午夜前已取得的部分成功值，避免把跨日数据写作昨日成功基线。失败快照的 `day` 为计划日期，`collected_at` 为实际失败完成时间；日报显示实际时间。计划日已完成后不重拉，次日仍按配置时刻执行。当前不保存逐项采集时间，需保留跨日部分成功值时再扩展该能力。
