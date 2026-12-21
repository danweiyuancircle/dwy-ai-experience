package database

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"gorm.io/gorm"
)

type testItem struct {
	ID   uint   `gorm:"primaryKey" json:"id"`
	Name string `gorm:"not null" json:"name"`
	ETimestamps
}

func TestOpen_EmptyDSN(t *testing.T) {
	for _, dsn := range []string{"", "   ", "\t\n"} {
		db, err := Open(EDBConfig{DSN: dsn})
		if err == nil {
			_ = db.Close()
			t.Fatalf("expected error for empty DSN %q, got nil", dsn)
		}
	}
}

func TestOpen_UnknownDriver(t *testing.T) {
	cases := []struct {
		name string
		cfg  EDBConfig
	}{
		{
			name: "explicit unknown driver",
			cfg:  EDBConfig{Driver: "mysql", DSN: "user:pass@tcp(localhost:3306)/app"},
		},
		{
			name: "unrecognized dsn without driver",
			cfg:  EDBConfig{DSN: "unknown://localhost/test"},
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			db, err := Open(tc.cfg)
			if err == nil {
				_ = db.Close()
				t.Fatalf("expected error for %s, got nil", tc.name)
			}
		})
	}
}

func TestDetectDriver(t *testing.T) {
	cases := []struct {
		name    string
		driver  string
		dsn     string
		want    string
		wantErr bool
	}{
		{name: "explicit postgres", driver: "postgres", dsn: "any", want: DriverPostgres},
		{name: "explicit postgres uppercase", driver: "POSTGRES", dsn: "any", want: DriverPostgres},
		{name: "explicit sqlite", driver: "sqlite", dsn: "any", want: DriverSQLite},
		{name: "explicit sqlite trimmed", driver: " SQLite ", dsn: "any", want: DriverSQLite},
		{name: "explicit unknown", driver: "oracle", dsn: "any", wantErr: true},
		{name: "postgres url", dsn: "postgres://user:pass@localhost:5432/mydb?sslmode=disable", want: DriverPostgres},
		{name: "postgresql url", dsn: "postgresql://localhost:5432/mydb", want: DriverPostgres},
		{name: "postgres kv dsn", dsn: "host=localhost user=app password=secret dbname=mydb port=5432", want: DriverPostgres},
		{name: "sqlite memory", dsn: ":memory:", want: DriverSQLite},
		{name: "sqlite file uri", dsn: "file:test.db?cache=shared&mode=memory", want: DriverSQLite},
		{name: "sqlite .db file", dsn: "/tmp/app.db", want: DriverSQLite},
		{name: "sqlite .sqlite file", dsn: "./data/app.sqlite", want: DriverSQLite},
		{name: "sqlite .sqlite3 with query", dsn: "/var/data/app.sqlite3?_busy_timeout=5000", want: DriverSQLite},
		{name: "unrecognized dsn", dsn: "http://example.com/db", wantErr: true},
		{name: "only host without dbname", dsn: "host=localhost port=5432", wantErr: true},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got, err := detectDriver(tc.driver, tc.dsn)
			if tc.wantErr {
				if err == nil {
					t.Fatalf("expected error, got driver %q", got)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Fatalf("detectDriver(%q, %q) = %q, want %q", tc.driver, tc.dsn, got, tc.want)
			}
		})
	}
}

func TestEDatabase_SQLiteMemory_CRUDSoftDeletePingClose(t *testing.T) {
	db, err := Open(EDBConfig{DSN: ":memory:"})
	if err != nil {
		t.Fatalf("Open(:memory:) failed: %v", err)
	}

	ctx := context.Background()
	if err := db.Ping(ctx); err != nil {
		t.Fatalf("Ping failed: %v", err)
	}

	if err := db.DB().AutoMigrate(&testItem{}); err != nil {
		t.Fatalf("AutoMigrate failed: %v", err)
	}

	item := testItem{Name: "alpha"}
	if err := db.DB().Create(&item).Error; err != nil {
		t.Fatalf("Create failed: %v", err)
	}
	if item.ID == 0 || item.CreatedAt.IsZero() || item.UpdatedAt.IsZero() {
		t.Fatalf("expected populated ID and timestamps, got %+v", item)
	}

	// 验证 ETimestamps JSON 序列化：包含 created_at/updated_at，隐藏 DeletedAt。
	rawJSON, err := json.Marshal(item)
	if err != nil {
		t.Fatalf("json.Marshal failed: %v", err)
	}
	var payload map[string]any
	if err := json.Unmarshal(rawJSON, &payload); err != nil {
		t.Fatalf("json.Unmarshal failed: %v", err)
	}
	if _, ok := payload["created_at"]; !ok {
		t.Fatalf("expected created_at in JSON: %s", rawJSON)
	}
	if _, ok := payload["updated_at"]; !ok {
		t.Fatalf("expected updated_at in JSON: %s", rawJSON)
	}
	if _, ok := payload["deleted_at"]; ok {
		t.Fatalf("expected deleted_at omitted from JSON: %s", rawJSON)
	}
	if _, ok := payload["DeletedAt"]; ok {
		t.Fatalf("expected DeletedAt omitted from JSON: %s", rawJSON)
	}

	// Update
	if err := db.DB().Model(&item).Update("name", "beta").Error; err != nil {
		t.Fatalf("Update failed: %v", err)
	}
	var loaded testItem
	if err := db.DB().First(&loaded, item.ID).Error; err != nil {
		t.Fatalf("First failed: %v", err)
	}
	if loaded.Name != "beta" {
		t.Fatalf("loaded.Name = %q, want %q", loaded.Name, "beta")
	}

	// Soft delete
	if err := db.DB().Delete(&loaded).Error; err != nil {
		t.Fatalf("Delete failed: %v", err)
	}
	var missing testItem
	err = db.DB().First(&missing, item.ID).Error
	if !errors.Is(err, gorm.ErrRecordNotFound) {
		t.Fatalf("expected ErrRecordNotFound after soft delete, got %v", err)
	}

	var deleted testItem
	if err := db.DB().Unscoped().First(&deleted, item.ID).Error; err != nil {
		t.Fatalf("Unscoped First failed: %v", err)
	}
	if !deleted.DeletedAt.Valid {
		t.Fatalf("expected DeletedAt.Valid == true")
	}

	// Close
	if err := db.Close(); err != nil {
		t.Fatalf("Close failed: %v", err)
	}
	if err := db.Ping(ctx); err == nil {
		t.Fatalf("expected Ping after Close to fail")
	}
}

func TestEDatabase_SQLiteMemory_ConcurrentQueriesNoTableLoss(t *testing.T) {
	db, err := Open(EDBConfig{DSN: ":memory:"})
	if err != nil {
		t.Fatalf("Open(:memory:) failed: %v", err)
	}
	defer func() { _ = db.Close() }()

	sqlDB, err := db.DB().DB()
	if err != nil {
		t.Fatalf("DB() failed: %v", err)
	}
	if got := sqlDB.Stats().MaxOpenConnections; got != 1 {
		t.Fatalf("SQLite :memory: MaxOpenConnections = %d, want 1", got)
	}

	if err := db.DB().AutoMigrate(&testItem{}); err != nil {
		t.Fatalf("AutoMigrate failed: %v", err)
	}
	if err := db.DB().Create(&testItem{Name: "seed"}).Error; err != nil {
		t.Fatalf("Create seed failed: %v", err)
	}

	const workers = 16
	const iterations = 20
	var wg sync.WaitGroup
	errCh := make(chan error, workers*iterations)

	for i := 0; i < workers; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for j := 0; j < iterations; j++ {
				var count int64
				if err := db.DB().Model(&testItem{}).Count(&count).Error; err != nil {
					errCh <- err
					return
				}
				if count < 1 {
					errCh <- errors.New("expected at least 1 row in memory sqlite")
					return
				}
			}
		}()
	}

	wg.Wait()
	close(errCh)
	for err := range errCh {
		t.Fatalf("concurrent query failed: %v", err)
	}
}

func TestEDatabase_PoolConfig(t *testing.T) {
	dbPath := filepath.Join(t.TempDir(), "pool.db")

	// 默认连接池配置：MaxOpenConns 默认 25。
	dbDefault, err := Open(EDBConfig{DSN: dbPath})
	if err != nil {
		t.Fatalf("Open default failed: %v", err)
	}
	defer func() { _ = dbDefault.Close() }()

	sqlDBDefault, err := dbDefault.DB().DB()
	if err != nil {
		t.Fatalf("DB() failed: %v", err)
	}
	if got := sqlDBDefault.Stats().MaxOpenConnections; got != 25 {
		t.Fatalf("default MaxOpenConnections = %d, want 25", got)
	}

	// 自定义连接池配置，且 MaxIdleConns 大于 MaxOpenConns 时应被约束。
	dbCustom, err := Open(EDBConfig{
		DSN:             dbPath,
		MaxOpenConns:    4,
		MaxIdleConns:    10,
		ConnMaxLifetime: 5 * time.Minute,
	})
	if err != nil {
		t.Fatalf("Open custom failed: %v", err)
	}
	defer func() { _ = dbCustom.Close() }()

	sqlDBCustom, err := dbCustom.DB().DB()
	if err != nil {
		t.Fatalf("DB() failed: %v", err)
	}
	if got := sqlDBCustom.Stats().MaxOpenConnections; got != 4 {
		t.Fatalf("custom MaxOpenConnections = %d, want 4", got)
	}

	// 畸形 PostgreSQL URL 不得在报错中泄露明文密码。
	_, err = Open(EDBConfig{
		Driver: DriverPostgres,
		DSN:    "postgres://admin:SUPER_SECRET_DB_PASS@localhost:5432/%zz",
	})
	if err == nil {
		t.Fatal("expected error for malformed postgres URL")
	}
	if strings.Contains(err.Error(), "SUPER_SECRET_DB_PASS") {
		t.Fatalf("database open error leaked password: %v", err)
	}
}

func TestEDatabase_SlogLoggerBridge(t *testing.T) {
	var buf bytes.Buffer
	slogger := slog.New(slog.NewJSONHandler(&buf, &slog.HandlerOptions{Level: slog.LevelDebug}))

	db, err := Open(EDBConfig{
		DSN:           ":memory:",
		SlowThreshold: time.Nanosecond,
		Logger:        slogger,
	})
	if err != nil {
		t.Fatalf("Open failed: %v", err)
	}
	defer func() { _ = db.Close() }()

	if err := db.DB().AutoMigrate(&testItem{}); err != nil {
		t.Fatalf("AutoMigrate failed: %v", err)
	}

	const secretValue = "super-secret-param-987654"
	if err := db.DB().Create(&testItem{Name: secretValue}).Error; err != nil {
		t.Fatalf("Create failed: %v", err)
	}

	// 清空建表和插入日志，聚焦后续慢查询、ErrRecordNotFound 和真实错误断言。
	buf.Reset()

	// 1. 慢查询：记录 WARN，保留 SQL 模板和耗时，禁止泄露绑定参数值。
	var found testItem
	if err := db.DB().Where("name = ?", secretValue).First(&found).Error; err != nil {
		t.Fatalf("First failed: %v", err)
	}
	slowOutput := buf.String()
	if !strings.Contains(slowOutput, `"level":"WARN"`) {
		t.Fatalf("expected WARN log for slow query, got: %s", slowOutput)
	}
	if !strings.Contains(slowOutput, `"sql"`) || !strings.Contains(slowOutput, `"elapsed_ms"`) {
		t.Fatalf("expected sql and elapsed_ms fields in slow query log, got: %s", slowOutput)
	}
	if strings.Contains(slowOutput, secretValue) {
		t.Fatalf("slow query log leaked bound parameter value: %s", slowOutput)
	}

	// 2. ErrRecordNotFound：忽略噪音，不输出 ERROR 日志。
	buf.Reset()
	var notFound testItem
	err = db.DB().Where("name = ?", "definitely-missing").First(&notFound).Error
	if !errors.Is(err, gorm.ErrRecordNotFound) {
		t.Fatalf("expected ErrRecordNotFound, got %v", err)
	}
	notFoundOutput := buf.String()
	if strings.Contains(notFoundOutput, `"level":"ERROR"`) {
		t.Fatalf("expected ErrRecordNotFound not to log ERROR, got: %s", notFoundOutput)
	}

	// 3. 真实 DB 错误：输出 ERROR 日志且不泄露参数值。
	buf.Reset()
	err = db.DB().Raw("SELECT * FROM nonexistent_table_xyz WHERE token = ?", secretValue).Scan(&found).Error
	if err == nil {
		t.Fatalf("expected error for invalid table query, got nil")
	}
	errOutput := buf.String()
	if !strings.Contains(errOutput, `"level":"ERROR"`) {
		t.Fatalf("expected ERROR log for DB error, got: %s", errOutput)
	}
	if !strings.Contains(errOutput, `"sql"`) || !strings.Contains(errOutput, `"error"`) {
		t.Fatalf("expected sql and error fields in DB error log, got: %s", errOutput)
	}
	if strings.Contains(errOutput, secretValue) {
		t.Fatalf("error log leaked bound parameter value: %s", errOutput)
	}
}
