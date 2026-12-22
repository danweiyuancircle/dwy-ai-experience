package payment

import (
	"context"
	"database/sql"
	"embed"
	"fmt"
	"strings"

	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/migrations"
)

//go:embed sql/*.sql sql/pg/*.sql
var embeddedMigrations embed.FS

// AutoMigrate 使用 GORM 自动迁移 payment_orders 与 payment_refunds 表（开发与单元测试快捷入口）。
func AutoMigrate(db *gorm.DB) error {
	if db == nil {
		return fmt.Errorf("payment: db is nil")
	}
	return db.AutoMigrate(AllModels()...)
}

// Migrate 使用内置 SQL + eapi/migrations 执行版本化迁移，记录表独立为 goose_db_version_payment。
// driver 必填，支持 "postgres"/"postgresql"/"pgx" 与 "sqlite"/"sqlite3"。
func Migrate(ctx context.Context, db *sql.DB, driver string) error {
	if db == nil {
		return fmt.Errorf("payment: sql.DB is nil")
	}
	normalized := strings.ToLower(strings.TrimSpace(driver))
	if normalized == "" {
		return fmt.Errorf("payment: migration driver must not be empty")
	}

	var subDir string
	switch normalized {
	case "postgres", "postgresql", "pgx":
		subDir = "sql/pg"
	case "sqlite", "sqlite3":
		subDir = "sql"
	default:
		return fmt.Errorf("payment: unsupported migration driver %q", driver)
	}

	migrator, err := migrations.New(
		db,
		normalized,
		embeddedMigrations,
		subDir,
		migrations.WithTableName("goose_db_version_payment"),
	)
	if err != nil {
		return err
	}
	return migrator.Up(ctx)
}
