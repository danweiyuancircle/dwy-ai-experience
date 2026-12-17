# Apple 通知

选择 `dwyeapi[apple]`，从 `dwyeapi.notify.apple` 使用 install_apple_notifications。按应用隔离环境、证书与标识，分别核对购买事件和 App Store Connect 事件。验证签名失败、重复事件和退款，账户与权益由宿主负责。

经营日报与周报使用 analytics，评论监控使用 reviews，评分使用 ratings。按数据源核对时区、统计日、报告是否齐全和去重键。缺报与零值分开处理。通知目标与失败重放见[通知投递](../notify/guide.md)。
