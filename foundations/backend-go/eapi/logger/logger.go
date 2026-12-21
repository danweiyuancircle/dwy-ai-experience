package logger

import (
	"fmt"
	"io"
	"log/slog"
	"os"
	"path/filepath"
	"strings"

	"gopkg.in/natefinch/lumberjack.v2"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
)

const (
	defaultMaxSizeMB  = 100
	defaultMaxBackups = 7
	defaultMaxAgeDays = 30
)

// ELogOptions 定义结构化日志器的输出格式、级别与文件轮转参数。
type ELogOptions struct {
	Environment string    // "dev" 使用 TextHandler，其余环境均使用 JSONHandler
	Level       string    // debug | info | warn | error（为空默认 info）
	FilePath    string    // 为空仅写 Output；非空时同时写入 lumberjack 轮转文件
	MaxSizeMB   int       // <=0 时默认 100MB
	MaxBackups  int       // <=0 时默认保留 7 个历史文件
	MaxAgeDays  int       // <=0 时默认保留 30 天
	Compress    *bool     // nil 时默认开启 gzip 压缩
	Output      io.Writer // 为空默认 os.Stdout，便于测试注入缓冲区
}

// ELogger 封装标准库 *slog.Logger 及其可选的轮转文件句柄生命周期。
// 启用文件输出时，调用方应在进程退出前调用 Close 释放文件句柄。
type ELogger struct {
	logger *slog.Logger
	closer io.Closer
}

// ParseLevel 将日志级别文本解析为 slog.Level，大小写不敏感；空字符串默认返回 slog.LevelInfo。
func ParseLevel(level string) (slog.Level, error) {
	switch strings.ToLower(strings.TrimSpace(level)) {
	case "", "info":
		return slog.LevelInfo, nil
	case "debug":
		return slog.LevelDebug, nil
	case "warn":
		return slog.LevelWarn, nil
	case "error":
		return slog.LevelError, nil
	default:
		return 0, fmt.Errorf("invalid log level %q: must be one of debug, info, warn, error", level)
	}
}

// New 根据选项创建结构化日志器。当 FilePath 非空时会自动创建父目录并开启双写轮转输出。
func New(opts ELogOptions) (*ELogger, error) {
	lvl, err := ParseLevel(opts.Level)
	if err != nil {
		return nil, err
	}

	out := opts.Output
	if out == nil {
		out = os.Stdout
	}

	var closer io.Closer
	if filePath := strings.TrimSpace(opts.FilePath); filePath != "" {
		if dir := filepath.Dir(filePath); dir != "" && dir != "." {
			if err := os.MkdirAll(dir, 0o755); err != nil {
				return nil, fmt.Errorf("create log directory %q: %w", dir, err)
			}
		}

		maxSize := opts.MaxSizeMB
		if maxSize <= 0 {
			maxSize = defaultMaxSizeMB
		}
		maxBackups := opts.MaxBackups
		if maxBackups <= 0 {
			maxBackups = defaultMaxBackups
		}
		maxAge := opts.MaxAgeDays
		if maxAge <= 0 {
			maxAge = defaultMaxAgeDays
		}
		compress := true
		if opts.Compress != nil {
			compress = *opts.Compress
		}

		rotator := &lumberjack.Logger{
			Filename:   filePath,
			MaxSize:    maxSize,
			MaxBackups: maxBackups,
			MaxAge:     maxAge,
			Compress:   compress,
		}
		closer = rotator
		out = io.MultiWriter(out, rotator)
	}

	handlerOpts := &slog.HandlerOptions{Level: lvl}
	var handler slog.Handler
	if (config.EBaseConfig{Environment: opts.Environment}).IsDev() {
		handler = slog.NewTextHandler(out, handlerOpts)
	} else {
		handler = slog.NewJSONHandler(out, handlerOpts)
	}

	return &ELogger{
		logger: slog.New(handler),
		closer: closer,
	}, nil
}

// Slog 返回底层 *slog.Logger 实例供业务直接记录日志。
func (l *ELogger) Slog() *slog.Logger {
	return l.logger
}

// Close 关闭关联的轮转日志文件句柄；未启用文件输出时直接返回 nil。
func (l *ELogger) Close() error {
	if l.closer == nil {
		return nil
	}
	return l.closer.Close()
}
