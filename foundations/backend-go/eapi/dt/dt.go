package dt

import (
	"time"
	_ "time/tzdata" // 内嵌 IANA 时区数据，避免精简容器镜像缺少系统 tzdata 时加载失败。
)

const (
	// DefaultLayout 是默认业务时间格式化模板（对应 Python "%Y-%m-%d %H:%M:%S"）。
	DefaultLayout = "2006-01-02 15:04:05"
	// DateLayout 是日期格式化模板（YYYY-MM-DD）。
	DateLayout = "2006-01-02"
)

// ShanghaiTZ 是业务统一使用的 Asia/Shanghai 时区。
var ShanghaiTZ = mustLoadLocation("Asia/Shanghai")

// UTC 是协议层（如 JWT、签名 URL）使用的 UTC 时区。
var UTC = time.UTC

func mustLoadLocation(name string) *time.Location {
	loc, err := time.LoadLocation(name)
	if err != nil {
		// 内嵌 tzdata 已加载，理论不会失败；兜底固定东八区保证进程不崩溃。
		return time.FixedZone(name, 8*3600)
	}
	return loc
}

// Now 返回当前 Asia/Shanghai 业务时间。
func Now() time.Time {
	return time.Now().In(ShanghaiTZ)
}

// NowStr 按指定 Go layout 格式化当前上海时间；layout 为空时使用 DefaultLayout。
func NowStr(layout string) string {
	if layout == "" {
		layout = DefaultLayout
	}
	return Now().Format(layout)
}

// Today 返回当前上海日期（时分秒归零，位于 ShanghaiTZ）。
func Today() time.Time {
	n := Now()
	return time.Date(n.Year(), n.Month(), n.Day(), 0, 0, 0, 0, ShanghaiTZ)
}

// TodayStr 返回当前上海日期字符串（YYYY-MM-DD）。
func TodayStr() string {
	return Now().Format(DateLayout)
}

// Timestamp 返回当前 Unix 秒级浮点时间戳。
func Timestamp() float64 {
	return float64(time.Now().UnixNano()) / float64(time.Second)
}

// After 返回当前上海时间加上偏移 d 后的时间。
func After(d time.Duration) time.Time {
	return Now().Add(d)
}

// Before 返回当前上海时间减去偏移 d 后的时间。
func Before(d time.Duration) time.Time {
	return Now().Add(-d)
}

// UTCNow 返回当前 UTC 时间，用于 JWT、HTTP 签名与协议过期校验。
func UTCNow() time.Time {
	return time.Now().UTC()
}

// UTCAfter 返回当前 UTC 时间加上偏移 d 后的时间。
func UTCAfter(d time.Duration) time.Time {
	return UTCNow().Add(d)
}

// UTCBefore 返回当前 UTC 时间减去偏移 d 后的时间。
func UTCBefore(d time.Duration) time.Time {
	return UTCNow().Add(-d)
}
