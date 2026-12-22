package migrations

import (
	"context"
	"testing"
	"testing/fstest"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
)

func testMigrationFS() fstest.MapFS {
	return fstest.MapFS{
		"sql/00001_create_users.sql": &fstest.MapFile{
			Data: []byte(`-- +goose Up
CREATE TABLE users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL
);

-- +goose Down
DROP TABLE users;
`),
		},
		"sql/00002_add_email.sql": &fstest.MapFile{
			Data: []byte(`-- +goose Up
ALTER TABLE users ADD COLUMN email TEXT NOT NULL DEFAULT '';

-- +goose Down
ALTER TABLE users DROP COLUMN email;
`),
		},
	}
}

func openTestSQLite(t *testing.T) *database.EDatabase {
	t.Helper()
	db, err := database.Open(database.EDBConfig{
		Driver: database.DriverSQLite,
		DSN:    ":memory:",
	})
	if err != nil {
		t.Fatalf("open sqlite memory db failed: %v", err)
	}
	t.Cleanup(func() { _ = db.Close() })
	return db
}

func TestNew_Validation(t *testing.T) {
	db := openTestSQLite(t)
	sqlDB, err := db.DB().DB()
	if err != nil {
		t.Fatalf("acquire sql.DB failed: %v", err)
	}
	fsys := testMigrationFS()

	if _, err := New(nil, "sqlite", fsys, "sql"); err == nil {
		t.Fatal("expected error for nil db")
	}
	if _, err := New(sqlDB, "sqlite", nil, "sql"); err == nil {
		t.Fatal("expected error for nil fsys")
	}
	if _, err := New(sqlDB, "mysql", fsys, "sql"); err == nil {
		t.Fatal("expected error for unsupported driver")
	}
	if _, err := New(sqlDB, "sqlite3", fsys, "sql", WithTableName("   ")); err == nil {
		t.Fatal("expected error for empty table name")
	}
	if _, err := NewFromDatabase(nil, fsys, "sql"); err == nil {
		t.Fatal("expected error for nil EDatabase")
	}
}

func TestMigrator_FullLifecycleAndIdempotency(t *testing.T) {
	ctx := context.Background()
	db := openTestSQLite(t)

	migrator, err := NewFromDatabase(db, testMigrationFS(), "sql", WithTableName("auth_migrations"))
	if err != nil {
		t.Fatalf("NewFromDatabase failed: %v", err)
	}

	// 初始状态：version=0，全部 pending
	v, err := migrator.Version(ctx)
	if err != nil {
		t.Fatalf("initial Version failed: %v", err)
	}
	if v != 0 {
		t.Fatalf("expected initial version 0, got %d", v)
	}

	statuses, err := migrator.Status(ctx)
	if err != nil {
		t.Fatalf("initial Status failed: %v", err)
	}
	if len(statuses) != 2 || statuses[0].State != "pending" || statuses[1].State != "pending" {
		t.Fatalf("unexpected initial statuses: %+v", statuses)
	}

	// UpTo 1
	if err := migrator.UpTo(ctx, 1); err != nil {
		t.Fatalf("UpTo(1) failed: %v", err)
	}
	v, err = migrator.Version(ctx)
	if err != nil || v != 1 {
		t.Fatalf("expected version 1, got %d (err=%v)", v, err)
	}

	// Up 应用剩余迁移
	if err := migrator.Up(ctx); err != nil {
		t.Fatalf("Up failed: %v", err)
	}
	v, err = migrator.Version(ctx)
	if err != nil || v != 2 {
		t.Fatalf("expected version 2, got %d (err=%v)", v, err)
	}

	// 幂等重复 Up
	if err := migrator.Up(ctx); err != nil {
		t.Fatalf("second Up failed: %v", err)
	}
	v, err = migrator.Version(ctx)
	if err != nil || v != 2 {
		t.Fatalf("expected version 2 after idempotent Up, got %d (err=%v)", v, err)
	}

	statuses, err = migrator.Status(ctx)
	if err != nil {
		t.Fatalf("Status after Up failed: %v", err)
	}
	if len(statuses) != 2 || statuses[0].State != "applied" || statuses[1].State != "applied" {
		t.Fatalf("expected all applied, got %+v", statuses)
	}

	// 验证自定义版本表确实生效
	var tableCount int
	if err := db.DB().Raw("SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name='auth_migrations'").Scan(&tableCount).Error; err != nil {
		t.Fatalf("query sqlite_master failed: %v", err)
	}
	if tableCount != 1 {
		t.Fatalf("expected custom version table auth_migrations to exist")
	}

	// Down 回滚一步
	if err := migrator.Down(ctx); err != nil {
		t.Fatalf("Down failed: %v", err)
	}
	v, err = migrator.Version(ctx)
	if err != nil || v != 1 {
		t.Fatalf("expected version 1 after Down, got %d (err=%v)", v, err)
	}

	// DownTo 0 回滚全部
	if err := migrator.DownTo(ctx, 0); err != nil {
		t.Fatalf("DownTo(0) failed: %v", err)
	}
	v, err = migrator.Version(ctx)
	if err != nil || v != 0 {
		t.Fatalf("expected version 0 after DownTo(0), got %d (err=%v)", v, err)
	}
}
