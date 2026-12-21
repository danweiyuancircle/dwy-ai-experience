// Package database 封装 GORM 连接管理与 slog 日志桥接。
// 注意：导入本包会在 init 阶段设置包级 gormlogger.RecorderParamsFilter 以全局过滤绑定参数，
// 确保慢查询与错误日志不泄露敏感参数值。
package database

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"

	"gorm.io/gorm"
	gormlogger "gorm.io/gorm/logger"
)

var (
	_ gormlogger.Interface = (*slogGormLogger)(nil)
	_ gorm.ParamsFilter    = (*slogGormLogger)(nil)
)

func init() {
	// GORM 的 Scan 路径通过包级 logger.Recorder 录制 SQL，绕过了实例上的 ParamsFilter；
	// 在包初始化阶段统一过滤绑定参数，确保日志仅保留 SQL 模板而不泄露敏感值。
	gormlogger.RecorderParamsFilter = func(_ context.Context, sql string, _ ...any) (string, []any) {
		return sql, nil
	}
}

type slogGormLogger struct {
	logger        *slog.Logger
	slowThreshold time.Duration
	level         gormlogger.LogLevel
}

func newSlogLogger(l *slog.Logger, slowThreshold time.Duration) *slogGormLogger {
	return &slogGormLogger{
		logger:        l,
		slowThreshold: slowThreshold,
		level:         gormlogger.Warn,
	}
}

func (l *slogGormLogger) LogMode(level gormlogger.LogLevel) gormlogger.Interface {
	cloned := *l
	cloned.level = level
	return &cloned
}

func (l *slogGormLogger) Info(ctx context.Context, msg string, data ...any) {
	if l.level >= gormlogger.Info {
		l.logger.InfoContext(ctx, fmt.Sprintf(msg, data...))
	}
}

func (l *slogGormLogger) Warn(ctx context.Context, msg string, data ...any) {
	if l.level >= gormlogger.Warn {
		l.logger.WarnContext(ctx, fmt.Sprintf(msg, data...))
	}
}

func (l *slogGormLogger) Error(ctx context.Context, msg string, data ...any) {
	if l.level >= gormlogger.Error {
		l.logger.ErrorContext(ctx, fmt.Sprintf(msg, data...))
	}
}

// ParamsFilter 丢弃绑定参数，确保日志仅记录 SQL 模板而不泄露敏感参数值。
func (l *slogGormLogger) ParamsFilter(_ context.Context, sql string, _ ...any) (string, []any) {
	return sql, nil
}

func (l *slogGormLogger) Trace(ctx context.Context, begin time.Time, fc func() (string, int64), err error) {
	if l.level <= gormlogger.Silent {
		return
	}

	elapsed := time.Since(begin)
	elapsedMs := float64(elapsed.Nanoseconds()) / 1e6

	switch {
	case err != nil && !errors.Is(err, gorm.ErrRecordNotFound) && !errors.Is(err, gormlogger.ErrRecordNotFound) && l.level >= gormlogger.Error:
		sql, rows := fc()
		l.logger.ErrorContext(ctx, "db query error",
			slog.String("sql", sql),
			slog.Int64("rows", rows),
			slog.Float64("elapsed_ms", elapsedMs),
			slog.String("error", err.Error()),
		)
	case l.slowThreshold > 0 && elapsed > l.slowThreshold && l.level >= gormlogger.Warn:
		sql, rows := fc()
		l.logger.WarnContext(ctx, "slow db query",
			slog.String("sql", sql),
			slog.Int64("rows", rows),
			slog.Float64("elapsed_ms", elapsedMs),
			slog.Duration("threshold", l.slowThreshold),
		)
	case l.level >= gormlogger.Info:
		sql, rows := fc()
		l.logger.InfoContext(ctx, "db query",
			slog.String("sql", sql),
			slog.Int64("rows", rows),
			slog.Float64("elapsed_ms", elapsedMs),
		)
	}
}
