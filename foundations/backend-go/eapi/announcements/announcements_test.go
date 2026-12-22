package announcements

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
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

func TestConfigValidate(t *testing.T) {
	cases := []struct {
		name    string
		cfg     EAnnouncementConfig
		wantErr bool
	}{
		{"default", DefaultConfig(), false},
		{"custom order", EAnnouncementConfig{MaxActiveReturned: 5, LevelPriority: []string{LevelInfo, LevelWarning, LevelMaintenance}}, false},
		{"max active zero", EAnnouncementConfig{MaxActiveReturned: 0, LevelPriority: DefaultLevelPriority()}, true},
		{"max active over 100", EAnnouncementConfig{MaxActiveReturned: 101, LevelPriority: DefaultLevelPriority()}, true},
		{"too few levels", EAnnouncementConfig{MaxActiveReturned: 10, LevelPriority: []string{LevelInfo, LevelWarning}}, true},
		{"duplicate levels", EAnnouncementConfig{MaxActiveReturned: 10, LevelPriority: []string{LevelInfo, LevelInfo, LevelWarning}}, true},
		{"invalid level", EAnnouncementConfig{MaxActiveReturned: 10, LevelPriority: []string{LevelInfo, LevelWarning, "urgent"}}, true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if err := tc.cfg.Validate(); (err != nil) != tc.wantErr {
				t.Fatalf("Validate() err=%v, wantErr=%v", err, tc.wantErr)
			}
		})
	}
}

func TestListActiveWindowAndPriority(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	now := time.Date(2026, 6, 1, 12, 0, 0, 0, time.UTC)
	svc.nowFunc = func() time.Time { return now }
	ctx := context.Background()

	// 生效边界：[published_at, expired_at)
	// 1. 恰好 published_at == now -> 命中
	aExactStart, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "exact-start-info", Content: "c", Level: LevelInfo,
		PublishedAt: now, ExpiredAt: now.Add(time.Hour),
	})
	if err != nil {
		t.Fatalf("create failed: %v", err)
	}
	// 2. 恰好 expired_at == now -> 不命中（右开）
	if _, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "exact-end-expired", Content: "c", Level: LevelMaintenance,
		PublishedAt: now.Add(-time.Hour), ExpiredAt: now,
	}); err != nil {
		t.Fatalf("create failed: %v", err)
	}
	// 3. 未来未生效 -> 不命中
	if _, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "future", Content: "c", Level: LevelMaintenance,
		PublishedAt: now.Add(time.Second), ExpiredAt: now.Add(time.Hour),
	}); err != nil {
		t.Fatalf("create failed: %v", err)
	}
	// 4. maintenance 早发布 & 晚发布
	aMaintOld, _ := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "maint-old", Content: "c", Level: LevelMaintenance,
		PublishedAt: now.Add(-2 * time.Hour), ExpiredAt: now.Add(time.Hour),
	})
	aMaintNew, _ := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "maint-new", Content: "c", Level: LevelMaintenance,
		PublishedAt: now.Add(-1 * time.Hour), ExpiredAt: now.Add(time.Hour),
	})
	// 5. warning
	aWarn, _ := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "warn", Content: "c", Level: LevelWarning,
		PublishedAt: now.Add(-30 * time.Minute), ExpiredAt: now.Add(time.Hour),
	})
	// 6. 已下架 -> 不命中
	aInactive, _ := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "inactive", Content: "c", Level: LevelMaintenance,
		PublishedAt: now.Add(-10 * time.Minute), ExpiredAt: now.Add(time.Hour),
	})
	inactive := false
	if _, err := svc.Update(ctx, aInactive.UUID, EAnnouncementUpdateInput{IsActive: &inactive}); err != nil {
		t.Fatalf("deactivate failed: %v", err)
	}

	// 默认优先级：maintenance > warning > info，同级按 published_at DESC
	active, err := svc.ListActive(ctx, DefaultConfig())
	if err != nil {
		t.Fatalf("ListActive failed: %v", err)
	}
	wantIDs := []string{aMaintNew.UUID, aMaintOld.UUID, aWarn.UUID, aExactStart.UUID}
	if len(active) != len(wantIDs) {
		t.Fatalf("len(active) = %d, want %d", len(active), len(wantIDs))
	}
	for i, want := range wantIDs {
		if active[i].UUID != want {
			t.Fatalf("active[%d].UUID = %s (%s), want %s", i, active[i].UUID, active[i].Title, want)
		}
	}

	// 自定义优先级 + MaxActiveReturned 截断
	customCfg := EAnnouncementConfig{
		MaxActiveReturned: 2,
		LevelPriority:     []string{LevelInfo, LevelWarning, LevelMaintenance},
	}
	limited, err := svc.ListActive(ctx, customCfg)
	if err != nil {
		t.Fatalf("ListActive custom failed: %v", err)
	}
	if len(limited) != 2 || limited[0].UUID != aExactStart.UUID || limited[1].UUID != aWarn.UUID {
		t.Fatalf("custom order/limit unexpected: %+v", limited)
	}
}

func TestServiceValidationAndCRUD(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	ctx := context.Background()
	t0 := time.Date(2026, 6, 1, 10, 0, 0, 0, time.UTC)

	// 过期时间等于生效时间 -> 422 INVALID_TIME_WINDOW
	if _, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "bad", Content: "c", Level: LevelInfo, PublishedAt: t0, ExpiredAt: t0,
	}); err == nil {
		t.Fatal("expected INVALID_TIME_WINDOW")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeInvalidTimeWindow || e.HTTPStatus != http.StatusUnprocessableEntity {
		t.Fatalf("unexpected err: %v", err)
	}

	// 不存在的公告 Get / Update / Delete -> 404
	if _, err := svc.Get(ctx, "missing-uuid"); err == nil {
		t.Fatal("expected 404")
	} else if e, ok := eapierrors.As(err); !ok || e.HTTPStatus != http.StatusNotFound || e.Message != "公告不存在" {
		t.Fatalf("unexpected get err: %v", err)
	}
	if err := svc.Delete(ctx, "missing-uuid"); err == nil {
		t.Fatal("expected 404 on delete")
	} else if e, ok := eapierrors.As(err); !ok || e.HTTPStatus != http.StatusNotFound {
		t.Fatalf("unexpected delete err: %v", err)
	}

	// 创建后更新：仅改 published_at 到晚于原 expired_at -> 合并校验返回 422
	ann, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "hello", Content: "world", PublishedAt: t0, ExpiredAt: t0.Add(time.Hour),
	})
	if err != nil {
		t.Fatalf("create failed: %v", err)
	}
	if ann.Level != LevelInfo {
		t.Fatalf("default level = %q, want info", ann.Level)
	}

	badPub := t0.Add(2 * time.Hour)
	if _, err := svc.Update(ctx, ann.UUID, EAnnouncementUpdateInput{PublishedAt: &badPub}); err == nil {
		t.Fatal("expected INVALID_TIME_WINDOW on update")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeInvalidTimeWindow {
		t.Fatalf("unexpected update err: %v", err)
	}

	// 硬删除后不可再查询
	if err := svc.Delete(ctx, ann.UUID); err != nil {
		t.Fatalf("delete failed: %v", err)
	}
	if _, err := svc.Get(ctx, ann.UUID); err == nil {
		t.Fatal("expected 404 after delete")
	}
}

func TestRoutesPublicAndAdmin(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	now := time.Date(2026, 6, 1, 12, 0, 0, 0, time.UTC)
	svc.nowFunc = func() time.Time { return now }

	r := gin.New()
	api := r.Group("/api/v1")
	RegisterPublicRoutes(api, svc, DefaultConfig())
	RegisterAdminRoutes(api, svc, func(c *gin.Context) {
		if c.GetHeader("X-Admin") != "1" {
			server.WriteError(c, eapierrors.Forbidden("需要管理员权限"), false)
			c.Abort()
			return
		}
		c.Next()
	})

	// 无管理员头访问管理端点 -> 403
	w := httptest.NewRecorder()
	r.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/v1/admin/announcements", nil))
	if w.Code != http.StatusForbidden {
		t.Fatalf("non-admin status=%d, want 403", w.Code)
	}

	// POST 创建 3 条公告（测试 RFC3339 与无时区 ISO 格式）
	payloads := []string{
		`{"title":"t1","content":"c1","level":"info","published_at":"2026-06-01T10:00:00Z","expired_at":"2026-06-01T15:00:00Z"}`,
		`{"title":"t2","content":"c2","level":"maintenance","published_at":"2026-06-01T11:00:00Z","expired_at":"2026-06-01T16:00:00Z"}`,
		`{"title":"t3","content":"c3","level":"warning","published_at":"2026-06-01T09:00:00","expired_at":"2026-06-01T23:00:00"}`,
	}
	var createdUUIDs []string
	for _, body := range payloads {
		w = httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodPost, "/api/v1/admin/announcements", bytes.NewBufferString(body))
		req.Header.Set("X-Admin", "1")
		req.Header.Set("Content-Type", "application/json")
		r.ServeHTTP(w, req)
		if w.Code != http.StatusCreated {
			t.Fatalf("create status=%d body=%s", w.Code, w.Body.String())
		}
		var env response.EResponse[EAnnouncementAdminResponse]
		if err := json.Unmarshal(w.Body.Bytes(), &env); err != nil {
			t.Fatalf("decode failed: %v", err)
		}
		createdUUIDs = append(createdUUIDs, env.Data.UUID)
	}

	// 管理端分页查询（page=1&page_size=2）
	w = httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/api/v1/admin/announcements?page=1&page_size=2", nil)
	req.Header.Set("X-Admin", "1")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("admin list status=%d body=%s", w.Code, w.Body.String())
	}
	var pageEnv response.EResponse[response.EPageData[EAnnouncementAdminResponse]]
	if err := json.Unmarshal(w.Body.Bytes(), &pageEnv); err != nil {
		t.Fatalf("decode page failed: %v", err)
	}
	if pageEnv.Data.Total != 3 || len(pageEnv.Data.Items) != 2 || pageEnv.Data.Page != 1 || pageEnv.Data.PageSize != 2 {
		t.Fatalf("unexpected page data: %+v", pageEnv.Data)
	}
	if pageEnv.Data.Items[0].Title != "t2" {
		t.Fatalf("expected newest published_at first (t2), got %q", pageEnv.Data.Items[0].Title)
	}

	// 公开列表返回生效且按优先级排序
	w = httptest.NewRecorder()
	r.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/v1/announcements", nil))
	if w.Code != http.StatusOK {
		t.Fatalf("public list status=%d body=%s", w.Code, w.Body.String())
	}
	var pubEnv response.EResponse[[]EAnnouncementResponse]
	if err := json.Unmarshal(w.Body.Bytes(), &pubEnv); err != nil {
		t.Fatalf("decode public list failed: %v", err)
	}
	if len(pubEnv.Data) != 3 || pubEnv.Data[0].Level != LevelMaintenance || pubEnv.Data[1].Level != LevelWarning || pubEnv.Data[2].Level != LevelInfo {
		t.Fatalf("unexpected public ordering: %+v", pubEnv.Data)
	}

	// PATCH 下架 t2
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodPatch, "/api/v1/admin/announcements/"+createdUUIDs[1], bytes.NewBufferString(`{"is_active":false}`))
	req.Header.Set("X-Admin", "1")
	req.Header.Set("Content-Type", "application/json")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("patch status=%d body=%s", w.Code, w.Body.String())
	}
	var patchEnv response.EResponse[EAnnouncementAdminResponse]
	_ = json.Unmarshal(w.Body.Bytes(), &patchEnv)
	if patchEnv.Data.IsActive {
		t.Fatal("expected is_active=false after PATCH")
	}

	// DELETE t1 -> 204
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodDelete, "/api/v1/admin/announcements/"+createdUUIDs[0], nil)
	req.Header.Set("X-Admin", "1")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusNoContent {
		t.Fatalf("delete status=%d, want 204", w.Code)
	}

	// 再次 DELETE -> 404
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodDelete, "/api/v1/admin/announcements/"+createdUUIDs[0], nil)
	req.Header.Set("X-Admin", "1")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusNotFound {
		t.Fatalf("second delete status=%d, want 404", w.Code)
	}
}

func TestTimezoneNormalizationUTCAndShanghai(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	// now = 2026-06-01 12:00:00+08:00 (= 2026-06-01 04:00:00Z)
	shanghaiNow := time.Date(2026, 6, 1, 12, 0, 0, 0, dt.ShanghaiTZ)
	svc.nowFunc = func() time.Time { return shanghaiNow }
	ctx := context.Background()

	// 1. UTC 公告：03:00Z..05:00Z (= 11:00+08..13:00+08) -> 当前生效且比 10:00+08 更新
	utcNewer, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title:       "utc-newer",
		Content:     "c",
		Level:       LevelInfo,
		PublishedAt: time.Date(2026, 6, 1, 3, 0, 0, 0, time.UTC),
		ExpiredAt:   time.Date(2026, 6, 1, 5, 0, 0, 0, time.UTC),
	})
	if err != nil {
		t.Fatalf("create utcNewer: %v", err)
	}

	// 2. +08:00 公告：10:00+08..14:00+08 -> 当前生效，但比 utcNewer 更早
	shOlder, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title:       "shanghai-older",
		Content:     "c",
		Level:       LevelInfo,
		PublishedAt: time.Date(2026, 6, 1, 10, 0, 0, 0, dt.ShanghaiTZ),
		ExpiredAt:   time.Date(2026, 6, 1, 14, 0, 0, 0, dt.ShanghaiTZ),
	})
	if err != nil {
		t.Fatalf("create shOlder: %v", err)
	}

	// 3. 未来 UTC 公告：04:30Z..06:00Z (= 12:30+08..14:00+08) -> 尚未生效，不得命中
	// （若未归一化到同一时区，SQLite 文本比较 "04:30:00+00:00" <= "12:00:00+08:00" 会误判命中）
	utcFuture, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title:       "utc-future",
		Content:     "c",
		Level:       LevelInfo,
		PublishedAt: time.Date(2026, 6, 1, 4, 30, 0, 0, time.UTC),
		ExpiredAt:   time.Date(2026, 6, 1, 6, 0, 0, 0, time.UTC),
	})
	if err != nil {
		t.Fatalf("create utcFuture: %v", err)
	}

	active, err := svc.ListActive(ctx, DefaultConfig())
	if err != nil {
		t.Fatalf("ListActive: %v", err)
	}
	if len(active) != 2 {
		t.Fatalf("expected 2 active announcements, got %d (%+v)", len(active), active)
	}
	if active[0].UUID != utcNewer.UUID || active[1].UUID != shOlder.UUID {
		t.Fatalf("unexpected active order: got [%s, %s], want [%s, %s]",
			active[0].Title, active[1].Title, utcNewer.Title, shOlder.Title)
	}

	// Update 将 utcFuture 改为 03:30Z..05:00Z (= 11:30+08..13:00+08)，应排到最前
	updatedPub := time.Date(2026, 6, 1, 3, 30, 0, 0, time.UTC)
	if _, err := svc.Update(ctx, utcFuture.UUID, EAnnouncementUpdateInput{PublishedAt: &updatedPub}); err != nil {
		t.Fatalf("update utcFuture: %v", err)
	}
	activeAfter, err := svc.ListActive(ctx, DefaultConfig())
	if err != nil {
		t.Fatalf("ListActive after update: %v", err)
	}
	if len(activeAfter) != 3 || activeAfter[0].UUID != utcFuture.UUID || activeAfter[1].UUID != utcNewer.UUID || activeAfter[2].UUID != shOlder.UUID {
		t.Fatalf("unexpected active order after update: %+v", activeAfter)
	}
}

func TestListAllHugePageOverflowProtection(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	ctx := context.Background()
	now := time.Date(2026, 6, 1, 12, 0, 0, 0, dt.ShanghaiTZ)

	if _, err := svc.Create(ctx, EAnnouncementCreateInput{
		Title: "only-one", Content: "c", Level: LevelInfo,
		PublishedAt: now, ExpiredAt: now.Add(time.Hour),
	}); err != nil {
		t.Fatalf("create: %v", err)
	}

	// Service 直接调用超大 page 不溢出、不报错，返回空列表与真实 total
	hugePage := math.MaxInt / 2
	rows, total, err := svc.ListAll(ctx, hugePage, DefaultAdminPageSize)
	if err != nil {
		t.Fatalf("ListAll huge page failed: %v", err)
	}
	if total != 1 || len(rows) != 0 {
		t.Fatalf("expected total=1 len=0 on huge page, got total=%d len=%d", total, len(rows))
	}

	// pageSize 超过 100 时截断为 100；<= 0 时保持默认 50
	rowsDef, totalDef, err := svc.ListAll(ctx, 1, 0)
	if err != nil || totalDef != 1 || len(rowsDef) != 1 {
		t.Fatalf("ListAll default pageSize failed: rows=%d total=%d err=%v", len(rowsDef), totalDef, err)
	}

	// HTTP 路由传超大 page 返回 200 空列表，不报 500
	r := gin.New()
	RegisterAdminRoutes(r.Group("/api/v1"), svc, nil)
	w := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, fmt.Sprintf("/api/v1/admin/announcements?page=%d&page_size=50", hugePage), nil)
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("HTTP huge page status=%d body=%s", w.Code, w.Body.String())
	}
	var env response.EResponse[response.EPageData[EAnnouncementAdminResponse]]
	if err := json.Unmarshal(w.Body.Bytes(), &env); err != nil {
		t.Fatalf("decode huge page resp: %v", err)
	}
	if env.Data.Total != 1 || len(env.Data.Items) != 0 {
		t.Fatalf("unexpected HTTP huge page data: %+v", env.Data)
	}
}
