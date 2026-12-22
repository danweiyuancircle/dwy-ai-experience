package migrations

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"io/fs"
	"strings"
	"time"

	"github.com/pressly/goose/v3"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
)

// DefaultVersionTable 为默认的迁移版本记录表名。
const DefaultVersionTable = "goose_db_version"

// EMigrationStatus 表示单条迁移脚本的当前应用状态。
type EMigrationStatus struct {
	Version   int64
	Path      string
	State     string
	AppliedAt time.Time
}

type config struct {
	tableName string
	logger    goose.Logger
}

// Option 定义 EMigrator 的可选配置项。
type Option func(*config)

// WithTableName 自定义迁移版本表名（如 "auth_migrations"），便于各业务模块隔离迁移历史。
func WithTableName(name string) Option {
	return func(c *config) {
		c.tableName = strings.TrimSpace(name)
	}
}

// WithLogger 指定 goose 迁移执行日志输出；未配置时默认静默（goose.NopLogger()）。
func WithLogger(logger goose.Logger) Option {
	return func(c *config) {
		c.logger = logger
	}
}

// EMigrator 封装 goose v3 数据库迁移能力，实例创建后并发安全。
type EMigrator struct {
	provider *goose.Provider
}

// New 基于 *sql.DB、驱动/方言名称和 fs.FS 创建迁移器。
// driver 支持 "postgres"/"postgresql" 与 "sqlite"/"sqlite3"；dir 为空或 "." 时直接读取 fsys 根目录，否则通过 fs.Sub 定位子目录。
func New(db *sql.DB, driver string, fsys fs.FS, dir string, opts ...Option) (*EMigrator, error) {
	if db == nil {
		return nil, errors.New("migrations: db must not be nil")
	}
	if fsys == nil {
		return nil, errors.New("migrations: fsys must not be nil")
	}

	dialect, err := resolveDialect(driver)
	if err != nil {
		return nil, err
	}

	cfg := config{
		tableName: DefaultVersionTable,
		logger:    goose.NopLogger(),
	}
	for _, opt := range opts {
		if opt != nil {
			opt(&cfg)
		}
	}
	if cfg.tableName == "" {
		return nil, errors.New("migrations: table name must not be empty")
	}

	subFS, err := resolveSubFS(fsys, dir)
	if err != nil {
		return nil, err
	}

	providerOpts := []goose.ProviderOption{
		goose.WithTableName(cfg.tableName),
	}
	if cfg.logger != nil {
		providerOpts = append(providerOpts, goose.WithLogger(cfg.logger))
	}

	provider, err := goose.NewProvider(dialect, db, subFS, providerOpts...)
	if err != nil {
		return nil, fmt.Errorf("migrations: create goose provider: %w", err)
	}
	return &EMigrator{provider: provider}, nil
}

// NewFromDatabase 直接从 *database.EDatabase 创建迁移器，自动识别 GORM 底层驱动方言。
func NewFromDatabase(db *database.EDatabase, fsys fs.FS, dir string, opts ...Option) (*EMigrator, error) {
	if db == nil || db.DB() == nil {
		return nil, errors.New("migrations: database must not be nil")
	}
	sqlDB, err := db.DB().DB()
	if err != nil {
		return nil, fmt.Errorf("migrations: acquire sql.DB: %w", err)
	}
	driver := db.DB().Dialector.Name()
	return New(sqlDB, driver, fsys, dir, opts...)
}

// Up 应用所有待执行的迁移脚本；幂等安全，无待执行脚本时返回 nil。
func (m *EMigrator) Up(ctx context.Context) error {
	if _, err := m.provider.Up(ctx); err != nil {
		return fmt.Errorf("migrations: up: %w", err)
	}
	return nil
}

// UpTo 将数据库迁移至指定版本（包含该版本）。
func (m *EMigrator) UpTo(ctx context.Context, version int64) error {
	if _, err := m.provider.UpTo(ctx, version); err != nil {
		return fmt.Errorf("migrations: up to %d: %w", version, err)
	}
	return nil
}

// Down 回滚最近一次已应用的迁移脚本。
func (m *EMigrator) Down(ctx context.Context) error {
	if _, err := m.provider.Down(ctx); err != nil {
		return fmt.Errorf("migrations: down: %w", err)
	}
	return nil
}

// DownTo 将数据库回滚至指定目标版本（version=0 表示回滚全部迁移）。
func (m *EMigrator) DownTo(ctx context.Context, version int64) error {
	if _, err := m.provider.DownTo(ctx, version); err != nil {
		return fmt.Errorf("migrations: down to %d: %w", version, err)
	}
	return nil
}

// Version 返回数据库当前已记录的最高迁移版本号；尚未应用任何迁移时返回 0。
func (m *EMigrator) Version(ctx context.Context) (int64, error) {
	v, err := m.provider.GetDBVersion(ctx)
	if err != nil {
		return 0, fmt.Errorf("migrations: get version: %w", err)
	}
	return v, nil
}

// Status 返回所有已注册迁移脚本的应用状态列表（pending / applied）。
func (m *EMigrator) Status(ctx context.Context) ([]EMigrationStatus, error) {
	items, err := m.provider.Status(ctx)
	if err != nil {
		return nil, fmt.Errorf("migrations: status: %w", err)
	}
	out := make([]EMigrationStatus, 0, len(items))
	for _, item := range items {
		var version int64
		var path string
		if item.Source != nil {
			version = item.Source.Version
			path = item.Source.Path
		}
		out = append(out, EMigrationStatus{
			Version:   version,
			Path:      path,
			State:     string(item.State),
			AppliedAt: item.AppliedAt,
		})
	}
	return out, nil
}

func resolveDialect(driver string) (goose.Dialect, error) {
	switch strings.ToLower(strings.TrimSpace(driver)) {
	case database.DriverPostgres, "postgresql", "pgx":
		return goose.DialectPostgres, nil
	case database.DriverSQLite, "sqlite3":
		return goose.DialectSQLite3, nil
	default:
		return "", fmt.Errorf("migrations: unsupported driver %q", driver)
	}
}

func resolveSubFS(fsys fs.FS, dir string) (fs.FS, error) {
	cleaned := strings.TrimSpace(dir)
	cleaned = strings.TrimPrefix(cleaned, "./")
	cleaned = strings.Trim(cleaned, "/")
	if cleaned == "" || cleaned == "." {
		return fsys, nil
	}
	sub, err := fs.Sub(fsys, cleaned)
	if err != nil {
		return nil, fmt.Errorf("migrations: open subdir %q: %w", dir, err)
	}
	return sub, nil
}
