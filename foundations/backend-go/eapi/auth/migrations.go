package auth

import (
	"context"
	"database/sql"
	"embed"
	"fmt"

	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/migrations"
)

//go:embed sql/*.sql
var migrationFS embed.FS

// AutoMigrate 使用 GORM 自动迁移认证模块的全部 13 张表，适合开发与测试环境快速建表。
func AutoMigrate(db *gorm.DB) error {
	if db == nil {
		return fmt.Errorf("auth: gorm db is required")
	}
	return db.AutoMigrate(AllModels()...)
}

// Migrate 使用内嵌的 goose SQL 迁移文件执行认证表结构升级，使用独立版本表 goose_db_version_auth。
// driver 支持 "postgres"/"postgresql" 和 "sqlite"/"sqlite3"。
func Migrate(ctx context.Context, db *sql.DB, driver string) error {
	if db == nil {
		return fmt.Errorf("auth: sql.DB is required")
	}
	migrator, err := migrations.New(
		db,
		driver,
		migrationFS,
		"sql",
		migrations.WithTableName("goose_db_version_auth"),
	)
	if err != nil {
		return fmt.Errorf("auth: init migrator: %w", err)
	}
	if err := migrator.Up(ctx); err != nil {
		return fmt.Errorf("auth: apply migrations: %w", err)
	}
	return nil
}
