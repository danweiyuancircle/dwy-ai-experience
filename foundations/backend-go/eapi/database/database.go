package database

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/url"
	"strings"
	"time"

	"github.com/glebarez/sqlite"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	gormlogger "gorm.io/gorm/logger"
)

const (
	// DriverPostgres 表示 PostgreSQL 数据库驱动。
	DriverPostgres = "postgres"
	// DriverSQLite 表示纯 Go SQLite 数据库驱动。
	DriverSQLite = "sqlite"

	defaultMaxOpenConns    = 25
	defaultMaxIdleConns    = 10
	defaultConnMaxLifetime = 30 * time.Minute
	defaultSlowThreshold   = 200 * time.Millisecond
)

// EDBConfig 定义数据库连接与连接池配置。
type EDBConfig struct {
	Driver          string        // "postgres" | "sqlite"；为空时根据 DSN 自动识别
	DSN             string        // 必填
	MaxOpenConns    int           // <=0 默认 25（SQLite ":memory:" 自动限制为 1，防止内存库多连接隔离丢失表）
	MaxIdleConns    int           // <=0 默认 10（不超过 MaxOpenConns）
	ConnMaxLifetime time.Duration // <=0 默认 30m
	SlowThreshold   time.Duration // <=0 默认 200ms
	Logger          *slog.Logger  // 可选，传入时桥接为 GORM logger 记录慢查询与错误（忽略 ErrRecordNotFound）
}

// ETimestamps 为业务模型提供统一的创建、更新与软删除时间戳字段。
type ETimestamps struct {
	CreatedAt time.Time      `gorm:"not null" json:"created_at"`
	UpdatedAt time.Time      `gorm:"not null" json:"updated_at"`
	DeletedAt gorm.DeletedAt `gorm:"index" json:"-"`
}

// EDatabase 封装 GORM 数据库连接及生命周期管理。
type EDatabase struct {
	db *gorm.DB
}

// Open 根据配置打开数据库连接，初始化连接池与可选的结构化日志桥接。
func Open(cfg EDBConfig) (*EDatabase, error) {
	dsn := strings.TrimSpace(cfg.DSN)
	if dsn == "" {
		return nil, errors.New("database: DSN is required")
	}

	driver, err := detectDriver(cfg.Driver, dsn)
	if err != nil {
		return nil, err
	}

	var dialector gorm.Dialector
	switch driver {
	case DriverPostgres:
		dialector = postgres.Open(dsn)
	case DriverSQLite:
		dialector = sqlite.Open(dsn)
	default:
		return nil, fmt.Errorf("database: unsupported driver %q", driver)
	}

	slowThreshold := cfg.SlowThreshold
	if slowThreshold <= 0 {
		slowThreshold = defaultSlowThreshold
	}

	gormLog := gormlogger.Discard
	if cfg.Logger != nil {
		gormLog = newSlogLogger(cfg.Logger, slowThreshold)
	}

	db, err := gorm.Open(dialector, &gorm.Config{
		Logger: gormLog,
	})
	if err != nil {
		var urlErr *url.Error
		if errors.As(err, &urlErr) {
			return nil, fmt.Errorf("database: open %s failed: %w", driver, urlErr.Err)
		}
		return nil, fmt.Errorf("database: open %s failed: %w", driver, err)
	}

	sqlDB, err := db.DB()
	if err != nil {
		return nil, fmt.Errorf("database: acquire sql.DB failed: %w", err)
	}

	maxOpen := cfg.MaxOpenConns
	if maxOpen <= 0 {
		maxOpen = defaultMaxOpenConns
	}
	maxIdle := cfg.MaxIdleConns
	if maxIdle <= 0 {
		maxIdle = defaultMaxIdleConns
	}
	isMemorySQLite := driver == DriverSQLite && isSQLiteMemoryDSN(dsn)
	// SQLite 内存库在每条独立连接上彼此隔离，未显式指定大于 1 时固定单连接以避免建第二条连接看到空库。
	if isMemorySQLite && cfg.MaxOpenConns <= 1 {
		maxOpen = 1
		maxIdle = 1
	}
	if maxIdle > maxOpen {
		maxIdle = maxOpen
	}

	connMaxLifetime := cfg.ConnMaxLifetime
	if connMaxLifetime <= 0 && !isMemorySQLite {
		connMaxLifetime = defaultConnMaxLifetime
	}

	sqlDB.SetMaxOpenConns(maxOpen)
	sqlDB.SetMaxIdleConns(maxIdle)
	sqlDB.SetConnMaxLifetime(connMaxLifetime)
	if isMemorySQLite {
		// 避免唯一内存库连接因空闲或生命周期被回收导致整库表与数据静默销毁。
		sqlDB.SetConnMaxIdleTime(0)
	}

	return &EDatabase{db: db}, nil
}

// DB 返回底层 *gorm.DB，供业务仓储直接使用。
func (d *EDatabase) DB() *gorm.DB {
	return d.db
}

// Ping 检查底层数据库连接是否可用。
func (d *EDatabase) Ping(ctx context.Context) error {
	sqlDB, err := d.db.DB()
	if err != nil {
		return err
	}
	return sqlDB.PingContext(ctx)
}

// Close 关闭底层数据库连接池。
func (d *EDatabase) Close() error {
	sqlDB, err := d.db.DB()
	if err != nil {
		return err
	}
	return sqlDB.Close()
}

func detectDriver(driver, dsn string) (string, error) {
	if normalized := strings.ToLower(strings.TrimSpace(driver)); normalized != "" {
		switch normalized {
		case DriverPostgres, DriverSQLite:
			return normalized, nil
		default:
			return "", fmt.Errorf("database: unsupported driver %q", driver)
		}
	}

	lower := strings.ToLower(strings.TrimSpace(dsn))
	if strings.HasPrefix(lower, "postgres://") ||
		strings.HasPrefix(lower, "postgresql://") ||
		(strings.Contains(lower, "host=") && strings.Contains(lower, "dbname=")) {
		return DriverPostgres, nil
	}

	if lower == ":memory:" || strings.HasPrefix(lower, "file:") {
		return DriverSQLite, nil
	}

	pathPart, _, _ := strings.Cut(lower, "?")
	if strings.HasSuffix(pathPart, ".db") ||
		strings.HasSuffix(pathPart, ".sqlite") ||
		strings.HasSuffix(pathPart, ".sqlite3") {
		return DriverSQLite, nil
	}

	return "", errors.New("database: unable to detect driver from DSN")
}

func isSQLiteMemoryDSN(dsn string) bool {
	lower := strings.ToLower(strings.TrimSpace(dsn))
	return lower == ":memory:" ||
		strings.HasPrefix(lower, "file::memory:") ||
		strings.Contains(lower, "mode=memory")
}
