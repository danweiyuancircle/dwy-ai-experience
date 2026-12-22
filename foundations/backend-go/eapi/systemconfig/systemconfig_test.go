package systemconfig

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

func init() {
	gin.SetMode(gin.TestMode)
}

func setupTestDB(t *testing.T) *gorm.DB {
	t.Helper()
	edb, err := database.Open(database.EDBConfig{
		Driver: database.DriverSQLite,
		DSN:    ":memory:",
	})
	if err != nil {
		t.Fatalf("open sqlite failed: %v", err)
	}
	t.Cleanup(func() { _ = edb.Close() })
	if err := AutoMigrate(edb.DB()); err != nil {
		t.Fatalf("automigrate failed: %v", err)
	}
	return edb.DB()
}

func setupTestRedis(t *testing.T) (*miniredis.Miniredis, *redis.Client) {
	t.Helper()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })
	return mr, rdb
}

func ptrFloat(v float64) *float64 { return &v }
func ptrInt(v int) *int           { return &v }
func ptrStr(v string) *string     { return &v }

func seedRateLimitGroup(t *testing.T, db *gorm.DB) {
	t.Helper()
	now := time.Date(2026, 6, 1, 10, 0, 0, 0, time.UTC)
	items := []ESystemConfigItem{
		{
			GroupKey: "auth.rate_limits", GroupTitle: "认证限流", GroupDescription: "登录与验证码频率控制",
			GroupLevel: "安全", GroupKind: "限流", LevelSort: 1, KindSort: 1, GroupListed: true, ConfirmOnSave: true,
			FieldKey: "window_seconds", Label: "统计窗口", ValueType: ValueTypeInt,
			ValueJSON: "900", DefaultValueJSON: "900", MinValue: ptrFloat(60), MaxValue: ptrFloat(86400),
			Unit: "秒", SortOrder: 1, Required: true, CreatedAt: now, UpdatedAt: now,
		},
		{
			GroupKey: "auth.rate_limits", GroupTitle: "认证限流", GroupDescription: "登录与验证码频率控制",
			GroupLevel: "安全", GroupKind: "限流", LevelSort: 1, KindSort: 1, GroupListed: true, ConfirmOnSave: true,
			FieldKey: "max_attempts", Label: "最大尝试次数", ValueType: ValueTypeInt,
			ValueJSON: "5", DefaultValueJSON: "5", MinValue: ptrFloat(1), MaxValue: ptrFloat(100),
			Unit: "次", SortOrder: 2, Required: true, CreatedAt: now, UpdatedAt: now.Add(time.Minute),
		},
		{
			GroupKey: "auth.rate_limits", GroupTitle: "认证限流", GroupDescription: "登录与验证码频率控制",
			GroupLevel: "安全", GroupKind: "限流", LevelSort: 1, KindSort: 1, GroupListed: true, ConfirmOnSave: true,
			FieldKey: "enabled", Label: "是否启用", ValueType: ValueTypeBool,
			ValueJSON: "true", DefaultValueJSON: "true",
			Unit: "", SortOrder: 3, Required: true, CreatedAt: now, UpdatedAt: now,
		},
		{
			GroupKey: "auth.rate_limits", GroupTitle: "认证限流", GroupDescription: "登录与验证码频率控制",
			GroupLevel: "安全", GroupKind: "限流", LevelSort: 1, KindSort: 1, GroupListed: true, ConfirmOnSave: true,
			FieldKey: "mode", Label: "限流模式", ValueType: ValueTypeEnum,
			ValueJSON: `"strict"`, DefaultValueJSON: `"strict"`, EnumOptionsJSON: ptrStr(`["strict","relaxed"]`),
			Unit: "", SortOrder: 4, Required: true, CreatedAt: now, UpdatedAt: now,
		},
	}
	for i := range items {
		if err := db.Create(&items[i]).Error; err != nil {
			t.Fatalf("seed item %s failed: %v", items[i].FieldKey, err)
		}
	}
}

func TestConfigValidate(t *testing.T) {
	if err := DefaultCenterConfig().Validate(); err != nil {
		t.Fatalf("default center config should be valid: %v", err)
	}
	if err := (EConfigCenterConfig{HighlightLimit: 0}).Validate(); err != nil {
		t.Fatalf("highlight_limit=0 should be valid: %v", err)
	}
	if err := (EConfigCenterConfig{HighlightLimit: -1}).Validate(); err == nil {
		t.Fatal("negative highlight_limit should fail")
	}
	if err := (EConfigCenterConfig{HighlightLimit: 41}).Validate(); err == nil {
		t.Fatal("highlight_limit=41 should fail")
	}

	if err := DefaultCacheConfig("myapp").Validate(); err != nil {
		t.Fatalf("default cache config should be valid: %v", err)
	}
	if err := (EConfigCacheConfig{Prefix: "", TTL: time.Minute}).Validate(); err == nil {
		t.Fatal("empty prefix should fail")
	}
	if err := (EConfigCacheConfig{Prefix: "my app", TTL: time.Minute}).Validate(); err == nil {
		t.Fatal("prefix with space should fail")
	}
	if err := (EConfigCacheConfig{Prefix: "myapp", TTL: 500 * time.Millisecond}).Validate(); err == nil {
		t.Fatal("TTL < 1s should fail")
	}
}

func TestFormatConfigDisplay(t *testing.T) {
	cases := []struct {
		name      string
		value     any
		unit      string
		valueType string
		want      string
	}{
		{"nil", nil, "", ValueTypeString, "未设置"},
		{"empty string", "", "", ValueTypeString, "未设置"},
		{"bool true", true, "", ValueTypeBool, "开"},
		{"bool false", false, "", ValueTypeBool, "关"},
		{"seconds day", int64(86400 * 2), "秒", ValueTypeInt, "2 天"},
		{"seconds hour", int64(7200), "秒", ValueTypeInt, "2 小时"},
		{"seconds minute", int64(900), "秒", ValueTypeInt, "15 分钟"},
		{"seconds raw", int64(90), "秒", ValueTypeInt, "90 秒"},
		{"bytes GB", int64(2 * sizeGB), "字节", ValueTypeInt, "2 GB"},
		{"bytes MB fractional", int64(sizeMB + sizeMB/2), "字节", ValueTypeInt, "1.5 MB"},
		{"bytes KB", int64(512 * sizeKB), "字节", ValueTypeInt, "512 KB"},
		{"bytes B", int64(500), "字节", ValueTypeInt, "500 B"},
		{"float with unit", 3.5, "元", ValueTypeFloat, "3.5 元"},
		{"plain string", "strict", "", ValueTypeEnum, "strict"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := FormatConfigDisplay(tc.value, tc.unit, tc.valueType); got != tc.want {
				t.Fatalf("FormatConfigDisplay(%v, %q, %q) = %q, want %q", tc.value, tc.unit, tc.valueType, got, tc.want)
			}
		})
	}
}

func TestValidateItemValue(t *testing.T) {
	intItem := ESystemConfigItem{Label: "窗口", ValueType: ValueTypeInt, MinValue: ptrFloat(10), MaxValue: ptrFloat(100)}
	if v, err := ValidateItemValue(intItem, json.Number("50")); err != nil || v != int64(50) {
		t.Fatalf("valid int failed: v=%v err=%v", v, err)
	}
	if _, err := ValidateItemValue(intItem, true); err == nil {
		t.Fatal("bool should be rejected for int")
	}
	if _, err := ValidateItemValue(intItem, 12.5); err == nil {
		t.Fatal("fractional float should be rejected for int")
	}
	if _, err := ValidateItemValue(intItem, 5); err == nil {
		t.Fatal("below min should fail")
	}
	if _, err := ValidateItemValue(intItem, 101); err == nil {
		t.Fatal("above max should fail")
	}

	floatItem := ESystemConfigItem{Label: "比例", ValueType: ValueTypeFloat, MinValue: ptrFloat(0), MaxValue: ptrFloat(1)}
	if v, err := ValidateItemValue(floatItem, 0.75); err != nil || v != 0.75 {
		t.Fatalf("valid float failed: v=%v err=%v", v, err)
	}
	if _, err := ValidateItemValue(floatItem, "0.5"); err == nil {
		t.Fatal("string should be rejected for float")
	}

	strItem := ESystemConfigItem{Label: "标题", ValueType: ValueTypeString, Required: true, MaxLength: ptrInt(4)}
	if v, err := ValidateItemValue(strItem, "测试标题"); err != nil || v != "测试标题" {
		t.Fatalf("valid utf8 string failed: v=%v err=%v", v, err)
	}
	if _, err := ValidateItemValue(strItem, ""); err == nil {
		t.Fatal("empty required string should fail")
	}
	if _, err := ValidateItemValue(strItem, "超过四个字"); err == nil {
		t.Fatal("over max_length string should fail")
	}

	enumItem := ESystemConfigItem{Label: "模式", ValueType: ValueTypeEnum, EnumOptionsJSON: ptrStr(`["a","b"]`)}
	if v, err := ValidateItemValue(enumItem, "a"); err != nil || v != "a" {
		t.Fatalf("valid enum failed: v=%v err=%v", v, err)
	}
	if _, err := ValidateItemValue(enumItem, "c"); err == nil {
		t.Fatal("unknown enum value should fail")
	}
}

func TestConfigCacheGetWriteInvalidate(t *testing.T) {
	db := setupTestDB(t)
	mr, rdb := setupTestRedis(t)
	seedRateLimitGroup(t, db)
	ctx := context.Background()

	cache, err := NewConfigCache(rdb, DefaultCacheConfig("app1"))
	if err != nil {
		t.Fatalf("NewConfigCache failed: %v", err)
	}

	type rateLimitCfg struct {
		WindowSeconds int64
		MaxAttempts   int64
		Enabled       bool
		Mode          string
	}
	validate := func(m map[string]any) (rateLimitCfg, error) {
		ws, ok1 := m["window_seconds"].(int64)
		ma, ok2 := m["max_attempts"].(int64)
		en, ok3 := m["enabled"].(bool)
		md, ok4 := m["mode"].(string)
		if !ok1 || !ok2 || !ok3 || !ok4 || ws < 60 {
			return rateLimitCfg{}, errors.New("invalid rate limit config")
		}
		return rateLimitCfg{WindowSeconds: ws, MaxAttempts: ma, Enabled: en, Mode: md}, nil
	}
	fallback := rateLimitCfg{WindowSeconds: 300, MaxAttempts: 3, Enabled: false, Mode: "relaxed"}

	// 1. 首次 miss -> 回源 DB 并 SET NX EX 回填缓存
	got := GetCached(ctx, cache, db, "auth.rate_limits", validate, fallback)
	if got.WindowSeconds != 900 || got.MaxAttempts != 5 || !got.Enabled || got.Mode != "strict" {
		t.Fatalf("unexpected cfg from db: %+v", got)
	}
	if !mr.Exists(cache.Key("auth.rate_limits")) {
		t.Fatal("expected cache key to be backfilled")
	}

	// 2. 缓存命中：改写缓存后应直接读缓存
	if err := cache.WriteCachedConfig(ctx, "auth.rate_limits", `{"window_seconds":1800,"max_attempts":10,"enabled":true,"mode":"relaxed"}`); err != nil {
		t.Fatalf("WriteCachedConfig failed: %v", err)
	}
	gotCached := GetCached(ctx, cache, db, "auth.rate_limits", validate, fallback)
	if gotCached.WindowSeconds != 1800 || gotCached.MaxAttempts != 10 || gotCached.Mode != "relaxed" {
		t.Fatalf("expected cached value, got %+v", gotCached)
	}

	// 3. 缓存损坏 -> 自动回源 DB
	_ = mr.Set(cache.Key("auth.rate_limits"), `{corrupted`)
	gotFallbackToDB := GetCached(ctx, cache, db, "auth.rate_limits", validate, fallback)
	if gotFallbackToDB.WindowSeconds != 900 {
		t.Fatalf("expected db value on corrupted cache, got %+v", gotFallbackToDB)
	}

	// 4. 缺失场景 -> 返回 fallback
	gotMissing := GetCached(ctx, cache, db, "missing.group", validate, fallback)
	if gotMissing != fallback {
		t.Fatalf("expected fallback for missing group, got %+v", gotMissing)
	}

	// 5. 失效缓存
	if err := cache.InvalidateCachedConfig(ctx, "auth.rate_limits"); err != nil {
		t.Fatalf("InvalidateCachedConfig failed: %v", err)
	}
	if mr.Exists(cache.Key("auth.rate_limits")) {
		t.Fatal("expected key deleted after invalidate")
	}
}

func TestServiceGroupsAndPatchAtomicity(t *testing.T) {
	db := setupTestDB(t)
	mr, rdb := setupTestRedis(t)
	seedRateLimitGroup(t, db)
	now := time.Date(2026, 6, 1, 10, 0, 0, 0, time.UTC)
	// 增加一个 group_listed=false 的组与一个未注册的组
	db.Create(&ESystemConfigItem{
		GroupKey: "hidden.group", GroupTitle: "隐藏组", GroupListed: false,
		FieldKey: "k", Label: "隐藏项", ValueType: ValueTypeString,
		ValueJSON: `"v"`, DefaultValueJSON: `"v"`, SortOrder: 1, CreatedAt: now, UpdatedAt: now,
	})
	db.Create(&ESystemConfigItem{
		GroupKey: "unregistered.group", GroupTitle: "未注册组", GroupListed: true,
		FieldKey: "k", Label: "未注册项", ValueType: ValueTypeString,
		ValueJSON: `"v"`, DefaultValueJSON: `"v"`, SortOrder: 1, CreatedAt: now, UpdatedAt: now,
	})

	cache, err := NewConfigCache(rdb, DefaultCacheConfig("svc"))
	if err != nil {
		t.Fatalf("NewConfigCache failed: %v", err)
	}

	svc, err := NewService(db, cache, EConfigCenterConfig{HighlightLimit: 2}, map[string]GroupValidator{
		"auth.rate_limits": func(values map[string]any) error {
			ws, _ := values["window_seconds"].(int64)
			ma, _ := values["max_attempts"].(int64)
			if ma*60 > ws {
				return errors.New("尝试次数与窗口比例不合理")
			}
			return nil
		},
		"hidden.group": nil,
	})
	if err != nil {
		t.Fatalf("NewService failed: %v", err)
	}

	ctx := context.Background()

	// FetchGroups 只返回已注册且 group_listed=true，并截取 HighlightLimit=2
	groups, err := svc.FetchGroups(ctx)
	if err != nil {
		t.Fatalf("FetchGroups failed: %v", err)
	}
	if len(groups) != 1 || groups[0].GroupKey != "auth.rate_limits" {
		t.Fatalf("unexpected groups: %+v", groups)
	}
	if groups[0].ItemCount != 4 || len(groups[0].Highlights) != 2 {
		t.Fatalf("unexpected item_count/highlights: count=%d highlights=%+v", groups[0].ItemCount, groups[0].Highlights)
	}
	if groups[0].Highlights[0].Text != "15 分钟" || groups[0].Highlights[1].Text != "5 次" {
		t.Fatalf("unexpected highlights text: %+v", groups[0].Highlights)
	}

	// 重复 field_key -> 422 且不修改 DB
	if _, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
		{FieldKey: "max_attempts", Value: 6},
		{FieldKey: "max_attempts", Value: 7},
	}); err == nil {
		t.Fatal("expected duplicate field_key error")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeConfigValidationFailed {
		t.Fatalf("unexpected err: %v", err)
	}

	// 行级校验失败 -> 事务回滚，第一项合法变更也不能落库
	if _, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
		{FieldKey: "max_attempts", Value: 8},
		{FieldKey: "window_seconds", Value: 10}, // < min 60
	}); err == nil {
		t.Fatal("expected validation failure")
	}
	vals, _ := LoadGroupValues(ctx, db, "auth.rate_limits")
	if vals["max_attempts"] != int64(5) {
		t.Fatalf("transaction should have rolled back, got max_attempts=%v", vals["max_attempts"])
	}

	// 整组自定义校验器失败 -> 422 且回滚
	if _, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
		{FieldKey: "window_seconds", Value: 120},
		{FieldKey: "max_attempts", Value: 10}, // 10*60 > 120
	}); err == nil {
		t.Fatal("expected group validator failure")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeConfigValidationFailed {
		t.Fatalf("unexpected err: %v", err)
	}

	// 合法更新 -> DB 提交并写穿 Redis
	detail, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
		{FieldKey: "window_seconds", Value: 1800},
		{FieldKey: "max_attempts", Value: 10},
	})
	if err != nil {
		t.Fatalf("valid PatchGroupValues failed: %v", err)
	}
	if detail.Items[0].Value != int64(1800) || detail.Items[1].Value != int64(10) {
		t.Fatalf("unexpected updated detail: %+v", detail.Items)
	}
	cachedStr, err := mr.Get(cache.Key("auth.rate_limits"))
	if err != nil {
		t.Fatalf("expected write-through cache key, err=%v", err)
	}
	cachedMap, err := decodeJSONMapNormalized([]byte(cachedStr))
	if err != nil || cachedMap["window_seconds"] != int64(1800) || cachedMap["max_attempts"] != int64(10) {
		t.Fatalf("unexpected cached payload: %s", cachedStr)
	}

	// Redis 关闭时写穿失败降级不阻塞 DB 提交
	mr.Close()
	if _, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
		{FieldKey: "enabled", Value: false},
	}); err != nil {
		t.Fatalf("patch should succeed even if redis fails: %v", err)
	}
	valsAfter, _ := LoadGroupValues(ctx, db, "auth.rate_limits")
	if valsAfter["enabled"] != false {
		t.Fatalf("expected enabled=false persisted in db, got %v", valsAfter["enabled"])
	}
}

func TestAdminRoutes(t *testing.T) {
	db := setupTestDB(t)
	_, rdb := setupTestRedis(t)
	seedRateLimitGroup(t, db)

	cache, _ := NewConfigCache(rdb, DefaultCacheConfig("http"))
	svc, err := NewService(db, cache, DefaultCenterConfig(), map[string]GroupValidator{
		"auth.rate_limits": nil,
	})
	if err != nil {
		t.Fatalf("NewService failed: %v", err)
	}

	r := gin.New()
	api := r.Group("/api/v1")
	RegisterAdminRoutes(api, svc, func(c *gin.Context) {
		if c.GetHeader("X-Admin") != "1" {
			server.WriteError(c, eapierrors.Forbidden("需要管理员权限"), false)
			c.Abort()
			return
		}
		c.Next()
	})

	// 1. 鉴权拦截 -> 403
	w := httptest.NewRecorder()
	r.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/v1/admin/system-config/groups", nil))
	if w.Code != http.StatusForbidden {
		t.Fatalf("non-admin status=%d, want 403", w.Code)
	}

	// 2. GET /groups
	w = httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/api/v1/admin/system-config/groups", nil)
	req.Header.Set("X-Admin", "1")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("GET groups status=%d body=%s", w.Code, w.Body.String())
	}
	var listEnv response.EResponse[EConfigGroupListPayload]
	if err := json.Unmarshal(w.Body.Bytes(), &listEnv); err != nil || len(listEnv.Data.Items) != 1 {
		t.Fatalf("unexpected groups payload: %s", w.Body.String())
	}

	// 3. GET /groups/:group_key 未注册 -> 404
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodGet, "/api/v1/admin/system-config/groups/unknown", nil)
	req.Header.Set("X-Admin", "1")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusNotFound {
		t.Fatalf("GET unknown group status=%d, want 404", w.Code)
	}

	// 4. PATCH /groups/:group_key
	w = httptest.NewRecorder()
	req = httptest.NewRequest(
		http.MethodPatch,
		"/api/v1/admin/system-config/groups/auth.rate_limits",
		bytes.NewBufferString(`{"items":[{"field_key":"window_seconds","value":1200},{"field_key":"mode","value":"relaxed"}]}`),
	)
	req.Header.Set("X-Admin", "1")
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("PATCH group status=%d body=%s", w.Code, w.Body.String())
	}

	// 5. PATCH /groups/:group_key/fields/:field_key（测试 bool false 零值）
	w = httptest.NewRecorder()
	req = httptest.NewRequest(
		http.MethodPatch,
		"/api/v1/admin/system-config/groups/auth.rate_limits/fields/enabled",
		bytes.NewBufferString(`{"value":false}`),
	)
	req.Header.Set("X-Admin", "1")
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("PATCH field status=%d body=%s", w.Code, w.Body.String())
	}
	var fieldEnv response.EResponse[EConfigFieldRow]
	if err := json.Unmarshal(w.Body.Bytes(), &fieldEnv); err != nil {
		t.Fatalf("decode field row failed: %v", err)
	}
	if fieldEnv.Data.FieldKey != "enabled" || fieldEnv.Data.Value != false {
		t.Fatalf("unexpected field row: %+v", fieldEnv.Data)
	}

	// 6. PATCH 单字段缺少 value 键 -> 422
	w = httptest.NewRecorder()
	req = httptest.NewRequest(
		http.MethodPatch,
		"/api/v1/admin/system-config/groups/auth.rate_limits/fields/enabled",
		bytes.NewBufferString(`{}`),
	)
	req.Header.Set("X-Admin", "1")
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("missing value status=%d, want 422", w.Code)
	}
}

func TestFloatValueCacheRoundTripAndNoSecondDBQuery(t *testing.T) {
	db := setupTestDB(t)
	_, rdb := setupTestRedis(t)
	now := time.Date(2026, 6, 1, 10, 0, 0, 0, time.UTC)

	if err := db.Create(&ESystemConfigItem{
		GroupKey: "billing.ratio", GroupTitle: "比例配置", GroupListed: true,
		FieldKey: "ratio", Label: "倍率", ValueType: ValueTypeFloat,
		ValueJSON: "1", DefaultValueJSON: "1", MinValue: ptrFloat(0), MaxValue: ptrFloat(10),
		SortOrder: 1, Required: true, CreatedAt: now, UpdatedAt: now,
	}).Error; err != nil {
		t.Fatalf("seed float item: %v", err)
	}

	var dbQueries atomic.Int32
	if err := db.Callback().Query().Before("gorm:query").Register("test_count_queries", func(_ *gorm.DB) {
		dbQueries.Add(1)
	}); err != nil {
		t.Fatalf("register query callback: %v", err)
	}

	cache, err := NewConfigCache(rdb, DefaultCacheConfig("floattest"))
	if err != nil {
		t.Fatalf("NewConfigCache: %v", err)
	}

	validate := func(m map[string]any) (float64, error) {
		r, ok := m["ratio"].(float64)
		if !ok {
			return 0, fmt.Errorf("expected float64 for ratio, got %T", m["ratio"])
		}
		return r, nil
	}

	ctx := context.Background()
	// 首次 miss -> 查 DB 并回填缓存
	v1 := GetCached(ctx, cache, db, "billing.ratio", validate, -1.0)
	if v1 != 1.0 {
		t.Fatalf("first GetCached = %v, want 1.0", v1)
	}
	if dbQueries.Load() != 1 {
		t.Fatalf("expected 1 DB query on miss, got %d", dbQueries.Load())
	}

	// 二次 hit -> 走缓存且仍为 float64，不再查 DB
	v2 := GetCached(ctx, cache, db, "billing.ratio", validate, -1.0)
	if v2 != 1.0 {
		t.Fatalf("second GetCached = %v, want 1.0", v2)
	}
	if dbQueries.Load() != 1 {
		t.Fatalf("expected cache hit without DB query, got %d queries", dbQueries.Load())
	}

	// 经 PatchGroupValues 写入整数形态 2 -> 写穿缓存后 GetCached 仍命中且返回 float64(2)
	svc, err := NewService(db, cache, DefaultCenterConfig(), map[string]GroupValidator{"billing.ratio": nil})
	if err != nil {
		t.Fatalf("NewService: %v", err)
	}
	if _, err := svc.PatchGroupValues(ctx, "billing.ratio", []EConfigFieldChange{
		{FieldKey: "ratio", Value: 2},
	}); err != nil {
		t.Fatalf("PatchGroupValues: %v", err)
	}
	beforeHit := dbQueries.Load()
	v3 := GetCached(ctx, cache, db, "billing.ratio", validate, -1.0)
	if v3 != 2.0 {
		t.Fatalf("third GetCached after patch = %v, want 2.0", v3)
	}
	if dbQueries.Load() != beforeHit {
		t.Fatalf("expected cache hit after patch write-through, queries jumped %d -> %d", beforeHit, dbQueries.Load())
	}
}

func TestCorruptedCacheSelfHealsWithCAS(t *testing.T) {
	db := setupTestDB(t)
	mr, rdb := setupTestRedis(t)
	seedRateLimitGroup(t, db)
	ctx := context.Background()

	var dbQueries atomic.Int32
	if err := db.Callback().Query().Before("gorm:query").Register("test_count_heal_queries", func(_ *gorm.DB) {
		dbQueries.Add(1)
	}); err != nil {
		t.Fatalf("register query callback: %v", err)
	}

	cache, err := NewConfigCache(rdb, DefaultCacheConfig("heal"))
	if err != nil {
		t.Fatalf("NewConfigCache: %v", err)
	}

	validate := func(m map[string]any) (int64, error) {
		ws, ok := m["window_seconds"].(int64)
		if !ok {
			return 0, errors.New("bad window_seconds")
		}
		return ws, nil
	}

	// 写入损坏缓存 -> 首次 GetCached 自动回源并 CAS 修复缓存
	_ = mr.Set(cache.Key("auth.rate_limits"), `{corrupted`)
	got1 := GetCached(ctx, cache, db, "auth.rate_limits", validate, int64(-1))
	if got1 != 900 {
		t.Fatalf("first GetCached on corrupted = %d, want 900", got1)
	}
	if dbQueries.Load() != 1 {
		t.Fatalf("expected 1 DB query during self-heal, got %d", dbQueries.Load())
	}
	if ttl := mr.TTL(cache.Key("auth.rate_limits")); ttl <= 0 {
		t.Fatalf("expected positive TTL after self-heal, got %v", ttl)
	}

	// 第二次直接命中已修复缓存，不再查 DB
	got2 := GetCached(ctx, cache, db, "auth.rate_limits", validate, int64(-1))
	if got2 != 900 {
		t.Fatalf("second GetCached after self-heal = %d, want 900", got2)
	}
	if dbQueries.Load() != 1 {
		t.Fatalf("expected cache hit after self-heal without extra DB query, got %d", dbQueries.Load())
	}

	// 验证 Lua CAS 不会覆盖并发期间已更新的新值
	_ = mr.Set(cache.Key("auth.rate_limits"), `{"window_seconds":1800}`)
	replaced, err := compareAndReplaceWithTTLScript.Run(
		ctx,
		rdb,
		[]string{cache.Key("auth.rate_limits")},
		`{corrupted`,
		`{"window_seconds":900}`,
		int64(60000),
	).Int64()
	if err != nil {
		t.Fatalf("CAS script error: %v", err)
	}
	if replaced != 0 {
		t.Fatalf("expected CAS NOT to overwrite newer value, got replaced=%d", replaced)
	}
	cur, _ := mr.Get(cache.Key("auth.rate_limits"))
	if cur != `{"window_seconds":1800}` {
		t.Fatalf("expected newer cache value preserved, got %s", cur)
	}
}

func TestServiceConcurrencyRegisterFetchAndPatch(t *testing.T) {
	dsn := filepath.Join(t.TempDir(), "syscfg.db") + "?_pragma=busy_timeout(5000)&_pragma=journal_mode(WAL)"
	edb, err := database.Open(database.EDBConfig{
		Driver: database.DriverSQLite,
		DSN:    dsn,
	})
	if err != nil {
		t.Fatalf("open sqlite failed: %v", err)
	}
	t.Cleanup(func() { _ = edb.Close() })
	db := edb.DB()
	if err := AutoMigrate(db); err != nil {
		t.Fatalf("automigrate failed: %v", err)
	}
	seedRateLimitGroup(t, db)

	mr, rdb := setupTestRedis(t)
	cache, err := NewConfigCache(rdb, DefaultCacheConfig("race"))
	if err != nil {
		t.Fatalf("NewConfigCache: %v", err)
	}
	svc, err := NewService(db, cache, DefaultCenterConfig(), map[string]GroupValidator{
		"auth.rate_limits": nil,
	})
	if err != nil {
		t.Fatalf("NewService: %v", err)
	}

	ctx := context.Background()
	var wg sync.WaitGroup

	// 并发 RegisterGroup + FetchGroups + HasGroup
	for i := range 10 {
		wg.Add(2)
		go func(idx int) {
			defer wg.Done()
			key := fmt.Sprintf("dynamic.group_%d", idx)
			svc.RegisterGroup(key, nil)
			_ = svc.HasGroup(key)
		}(i)
		go func() {
			defer wg.Done()
			if _, err := svc.FetchGroups(ctx); err != nil {
				t.Errorf("FetchGroups failed: %v", err)
			}
		}()
	}

	// 并发 PatchGroupValues 同一组
	for i := range 12 {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			val := 600 + idx*60
			if _, err := svc.PatchGroupValues(ctx, "auth.rate_limits", []EConfigFieldChange{
				{FieldKey: "window_seconds", Value: val},
			}); err != nil {
				t.Errorf("PatchGroupValues(%d) failed: %v", val, err)
			}
		}(i)
	}
	wg.Wait()

	// 并发结束后，Redis 中的值必须与 DB 最终状态完全一致
	dbVals, err := LoadGroupValues(ctx, db, "auth.rate_limits")
	if err != nil {
		t.Fatalf("LoadGroupValues: %v", err)
	}
	cachedRaw, err := mr.Get(cache.Key("auth.rate_limits"))
	if err != nil {
		t.Fatalf("get redis cache: %v", err)
	}
	cachedVals, err := decodeJSONMapNormalized([]byte(cachedRaw))
	if err != nil {
		t.Fatalf("decode cached json: %v", err)
	}
	if cachedVals["window_seconds"] != dbVals["window_seconds"] {
		t.Fatalf("cache/db drift detected: redis=%v db=%v", cachedVals["window_seconds"], dbVals["window_seconds"])
	}
}
