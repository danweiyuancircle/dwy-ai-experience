package downloads

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/storage"
)

var errForbidden = errors.New("forbidden")

type quotaCall struct {
	op     string
	amount int64
}

type fakeProviders struct {
	mu           sync.Mutex
	bucket       string
	fileSize     int64
	sigHash      string
	events       []EDownloadEvent
	listLogsErr  error
	readEventErr error
	calls        []quotaCall
	holdCheckErr error
}

func newFakeProviders() *fakeProviders {
	return &fakeProviders{
		bucket:   "private",
		fileSize: 100,
		sigHash:  strings.Repeat("x", 64),
	}
}

func (p *fakeProviders) Authorize(_ context.Context, userID int64, _, _ string) (string, error) {
	if userID != 7 {
		return "", errForbidden
	}
	return "data/file", nil
}

func (p *fakeProviders) Bucket() string {
	return p.bucket
}

func (p *fakeProviders) Stat(_ context.Context, key string) (storage.EObjectInfo, error) {
	p.mu.Lock()
	size := p.fileSize
	p.mu.Unlock()
	return storage.EObjectInfo{Key: key, SizeBytes: size}, nil
}

func (p *fakeProviders) PresignDownload(_ context.Context, _, qid string, ttl time.Duration) (storage.ESignedLink, error) {
	return storage.ESignedLink{
		QID:           qid,
		ExpiresAt:     time.Now().UTC().Add(ttl),
		URL:           "https://example.org/private/data/file?X-Amz-Signature=top-secret-sig",
		SignatureHash: p.sigHash,
	}, nil
}

func (p *fakeProviders) ListLogs(_ context.Context) ([]string, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.listLogsErr != nil {
		return nil, p.listLogsErr
	}
	keys := make([]string, len(p.events))
	for i := range p.events {
		keys[i] = fmt.Sprintf("log-%d", i)
	}
	return keys, nil
}

func (p *fakeProviders) ReadEvents(_ context.Context, key string) ([]EDownloadEvent, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.readEventErr != nil {
		return nil, p.readEventErr
	}
	var idx int
	if _, err := fmt.Sscanf(key, "log-%d", &idx); err != nil || idx < 0 || idx >= len(p.events) {
		return nil, fmt.Errorf("unknown log key %q", key)
	}
	return []EDownloadEvent{p.events[idx]}, nil
}

func (p *fakeProviders) Reserve(_ context.Context, _ *gorm.DB, row *EDownload) (HoldMap, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.calls = append(p.calls, quotaCall{op: "hold", amount: row.FileSize})
	return HoldMap{"source": "test"}, nil
}

func (p *fakeProviders) Settle(_ context.Context, _ *gorm.DB, row *EDownload, amount int64) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	if row.Hold["source"] != "test" {
		p.holdCheckErr = fmt.Errorf("unexpected hold: %#v", row.Hold)
		return p.holdCheckErr
	}
	p.calls = append(p.calls, quotaCall{op: "settle", amount: amount})
	return nil
}

func (p *fakeProviders) ChargeExtra(_ context.Context, _ *gorm.DB, _ *EDownload, amount int64) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.calls = append(p.calls, quotaCall{op: "extra", amount: amount})
	return nil
}

func (p *fakeProviders) Release(_ context.Context, _ *gorm.DB, _ *EDownload) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.calls = append(p.calls, quotaCall{op: "release", amount: 0})
	return nil
}

func (p *fakeProviders) getCalls() []quotaCall {
	p.mu.Lock()
	defer p.mu.Unlock()
	cp := make([]quotaCall, len(p.calls))
	copy(cp, p.calls)
	return cp
}

func (p *fakeProviders) appendEvents(ev ...EDownloadEvent) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.events = append(p.events, ev...)
}

func setupDownloadsTest(t *testing.T, cfg EDownloadConfig, logger *slog.Logger) (*EDownloadManager, *fakeProviders, *gorm.DB) {
	t.Helper()
	edb, err := database.Open(database.EDBConfig{
		Driver: database.DriverSQLite,
		DSN:    ":memory:",
	})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	t.Cleanup(func() { _ = edb.Close() })

	if err := AutoMigrate(edb.DB()); err != nil {
		t.Fatalf("AutoMigrate: %v", err)
	}

	providers := newFakeProviders()
	mgr, err := NewDownloadManager(EDownloadManagerOptions{
		Storage:       providers,
		AccessLogs:    providers,
		Authorization: providers,
		Quota:         providers,
		Repository:    NewGORMDownloadRepository(edb.DB()),
		Config:        cfg,
		Logger:        logger,
	})
	if err != nil {
		t.Fatalf("NewDownloadManager: %v", err)
	}
	return mgr, providers, edb.DB()
}

func TestEDownloadConfigValidate(t *testing.T) {
	if err := DefaultDownloadConfig().Validate(); err != nil {
		t.Fatalf("default config should be valid: %v", err)
	}

	badConfigs := []EDownloadConfig{
		{TTL: 0, ReconcileInterval: time.Minute, SettlementGrace: time.Hour},
		{TTL: 3601 * time.Second, ReconcileInterval: time.Minute, SettlementGrace: time.Hour},
		{TTL: 1500 * time.Millisecond, ReconcileInterval: time.Minute, SettlementGrace: time.Hour},
		{TTL: 60 * time.Second, ReconcileInterval: 0, SettlementGrace: time.Hour},
		{TTL: 60 * time.Second, ReconcileInterval: -time.Second, SettlementGrace: time.Hour},
		{TTL: 60 * time.Second, ReconcileInterval: time.Minute, SettlementGrace: -time.Second},
	}
	for i, cfg := range badConfigs {
		if err := cfg.Validate(); err == nil {
			t.Fatalf("case %d expected validation error for %+v", i, cfg)
		}
	}

	zeroGrace := EDownloadConfig{
		TTL:                60 * time.Second,
		ReconcileInterval:  time.Minute,
		SettlementGrace:    0,
		SettlementGraceSet: true,
	}
	if err := zeroGrace.Validate(); err != nil {
		t.Fatalf("zero grace should be valid: %v", err)
	}
}

func TestIssueReplayAndLateCharge(t *testing.T) {
	ctx := context.Background()
	mgr, providers, _ := setupDownloadsTest(t, EDownloadConfig{}, nil)

	// 默认配置检查
	if mgr.Config().TTL != 300*time.Second || mgr.Config().ReconcileInterval != 300*time.Second || mgr.Config().SettlementGrace != 3600*time.Second {
		t.Fatalf("unexpected default config: %+v", mgr.Config())
	}

	// 未授权用户不可签发，也不触发冻结
	_, err := mgr.Issue(ctx, EIssueRequest{UserID: 8, Resource: "book", ResourceID: "1", Channel: "web"})
	if !errors.Is(err, errForbidden) {
		t.Fatalf("expected errForbidden, got %v", err)
	}
	if len(providers.getCalls()) != 0 {
		t.Fatalf("expected no quota calls on auth failure, got %+v", providers.getCalls())
	}

	// 正常签发并冻结
	link, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "1", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}

	// 同一 request_id 重复出现在两份日志中，幂等仅消费一次
	ev := EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "request1",
		Sent:          100,
	}
	providers.appendEvents(ev, ev)
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile 1: %v", err)
	}

	// 已释放后迟到流量触发 ChargeExtra
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "request2",
		Sent:          70,
	})
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile 2: %v", err)
	}
	// 再次对账无新日志，完全幂等
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile 3: %v", err)
	}

	wantCalls := []quotaCall{
		{op: "hold", amount: 100},
		{op: "settle", amount: 100},
		{op: "extra", amount: 70},
	}
	if got := providers.getCalls(); !reflect.DeepEqual(got, wantCalls) {
		t.Fatalf("calls mismatch:\n got: %+v\nwant: %+v", got, wantCalls)
	}

	// 其他用户查询返回 nil
	otherRow, err := mgr.GetDownload(ctx, 8, link.QID)
	if err != nil || otherRow != nil {
		t.Fatalf("expected (nil, nil) for non-owner, got (%+v, %v)", otherRow, err)
	}

	ownerRow, err := mgr.GetDownload(ctx, 7, link.QID)
	if err != nil || ownerRow == nil {
		t.Fatalf("GetDownload owner: %v", err)
	}
	if ownerRow.ActualBytes != 170 || ownerRow.RequestCount != 2 || !ownerRow.Released {
		t.Fatalf("unexpected download state: %+v", ownerRow)
	}
}

func TestSegmentedDownloadTriggersSettleWhenReachingFileSize(t *testing.T) {
	ctx := context.Background()
	mgr, providers, _ := setupDownloadsTest(t, EDownloadConfig{}, nil)

	link, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "1", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}

	// 第一段 40B，未满 100B，不结算
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "seg-1",
		Sent:          40,
	})
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile seg-1: %v", err)
	}
	row, _ := mgr.GetDownload(ctx, 7, link.QID)
	if row.Released || row.ActualBytes != 40 || row.RequestCount != 1 {
		t.Fatalf("unexpected state after seg-1: %+v", row)
	}
	if got := providers.getCalls(); !reflect.DeepEqual(got, []quotaCall{{op: "hold", amount: 100}}) {
		t.Fatalf("unexpected calls after seg-1: %+v", got)
	}

	// 第二段 60B，累计达到 100B，触发 Settle 并释放
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "seg-2",
		Sent:          60,
	})
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile seg-2: %v", err)
	}
	row, _ = mgr.GetDownload(ctx, 7, link.QID)
	if !row.Released || row.ActualBytes != 100 || row.RequestCount != 2 {
		t.Fatalf("unexpected state after seg-2: %+v", row)
	}
	want := []quotaCall{{op: "hold", amount: 100}, {op: "settle", amount: 100}}
	if got := providers.getCalls(); !reflect.DeepEqual(got, want) {
		t.Fatalf("calls mismatch: got %+v, want %+v", got, want)
	}
}

func TestExpireSettlementGraceReleaseAndPartialSettle(t *testing.T) {
	ctx := context.Background()
	mgr, providers, db := setupDownloadsTest(t, EDownloadConfig{}, nil)

	// 场景 A：宽限期到期且无流量 -> Release，后续迟到流量走 ChargeExtra
	emptyLink, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "empty", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue empty: %v", err)
	}
	// 场景 B：宽限期到期且有部分流量（35B < 100B）-> Settle(35)
	partialLink, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "partial", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue partial: %v", err)
	}
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           partialLink.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "partial-1",
		Sent:          35,
	})
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile before expiry: %v", err)
	}

	// 将两条记录的 expires_at 调早 2 小时（超过默认 1 小时宽限期）
	expiredAt := time.Now().UTC().Add(-2 * time.Hour)
	if err := db.Model(&EDownload{}).
		Where("qid IN ?", []string{emptyLink.QID, partialLink.QID}).
		Update("expires_at", expiredAt).Error; err != nil {
		t.Fatalf("backdate expires_at: %v", err)
	}

	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile after expiry: %v", err)
	}

	emptyRow, _ := mgr.GetDownload(ctx, 7, emptyLink.QID)
	partialRow, _ := mgr.GetDownload(ctx, 7, partialLink.QID)
	if !emptyRow.Released || !partialRow.Released {
		t.Fatalf("expected both released: empty=%+v partial=%+v", emptyRow, partialRow)
	}

	// 空单释放后迟到流量走 ChargeExtra
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           emptyLink.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "late-1",
		Sent:          50,
	})
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile late event: %v", err)
	}

	calls := providers.getCalls()
	// 断言包含两次 hold、一次 release(0)、一次 settle(35) 和最后一次 extra(50)
	var gotRelease, gotPartialSettle, gotExtra bool
	for _, c := range calls {
		if c.op == "release" && c.amount == 0 {
			gotRelease = true
		}
		if c.op == "settle" && c.amount == 35 {
			gotPartialSettle = true
		}
		if c.op == "extra" && c.amount == 50 {
			gotExtra = true
		}
	}
	if !gotRelease || !gotPartialSettle || !gotExtra {
		t.Fatalf("missing expected quota calls in %+v", calls)
	}
}

func TestLogFailureDoesNotPrematurelyRelease(t *testing.T) {
	ctx := context.Background()
	mgr, providers, db := setupDownloadsTest(t, EDownloadConfig{}, nil)

	link, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "1", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}
	if err := db.Model(&EDownload{}).
		Where("qid = ?", link.QID).
		Update("expires_at", time.Now().UTC().Add(-2*time.Hour)).Error; err != nil {
		t.Fatalf("backdate expires_at: %v", err)
	}

	// 1. ListLogs 失败时不得触发 Expire
	providers.listLogsErr = errors.New("log listing outage")
	if err := mgr.Reconcile(ctx); err == nil {
		t.Fatal("expected ListLogs error")
	}
	row, _ := mgr.GetDownload(ctx, 7, link.QID)
	if row.Released {
		t.Fatal("download must not be released when ListLogs fails")
	}

	// 2. ReadEvents 失败时同样不得触发 Expire
	providers.listLogsErr = nil
	providers.appendEvents(EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "req-1",
		Sent:          100,
	})
	providers.readEventErr = errors.New("signed url https://example.org/?X-Amz-Signature=SECRET_LEAK")
	if err := mgr.Reconcile(ctx); err == nil {
		t.Fatal("expected ReadEvents error")
	}
	row, _ = mgr.GetDownload(ctx, 7, link.QID)
	if row.Released {
		t.Fatal("download must not be released when ReadEvents fails")
	}
	if got := providers.getCalls(); !reflect.DeepEqual(got, []quotaCall{{op: "hold", amount: 100}}) {
		t.Fatalf("unexpected quota calls during log outage: %+v", got)
	}
}

type syncBuffer struct {
	mu  sync.Mutex
	buf bytes.Buffer
}

func (b *syncBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.Write(p)
}

func (b *syncBuffer) String() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.String()
}

func TestRunPeriodicAndSanitizedErrorLogging(t *testing.T) {
	var logBuf syncBuffer
	logger := slog.New(slog.NewTextHandler(&logBuf, nil))

	cfg := EDownloadConfig{
		TTL:                300 * time.Second,
		ReconcileInterval:  20 * time.Millisecond,
		SettlementGrace:    3600 * time.Second,
		SettlementGraceSet: true,
	}
	mgr, providers, _ := setupDownloadsTest(t, cfg, logger)

	link, err := mgr.Issue(context.Background(), EIssueRequest{UserID: 7, Resource: "book", ResourceID: "1", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}

	// 先制造一次带敏感签名的错误，验证 Run 日志不泄露异常原文且继续后续周期
	providers.mu.Lock()
	providers.listLogsErr = errors.New("upstream failed for https://example.org?X-Amz-Signature=SUPER_SECRET_TOKEN")
	providers.mu.Unlock()

	runCtx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	go func() {
		done <- mgr.Run(runCtx)
	}()

	// 等待首次失败日志记录
	deadline := time.Now().Add(2 * time.Second)
	for time.Now().Before(deadline) {
		if strings.Contains(logBuf.String(), "download_reconciliation_failed") {
			break
		}
		time.Sleep(10 * time.Millisecond)
	}
	if !strings.Contains(logBuf.String(), "download_reconciliation_failed") {
		cancel()
		t.Fatal("expected failure log entry")
	}
	if strings.Contains(logBuf.String(), "SUPER_SECRET_TOKEN") || strings.Contains(logBuf.String(), "X-Amz-Signature") {
		cancel()
		t.Fatalf("log leaked sensitive error text: %s", logBuf.String())
	}

	// 恢复日志读取并注入完整下载事件，验证后续周期自动完成结算
	providers.mu.Lock()
	providers.listLogsErr = nil
	providers.events = append(providers.events, EDownloadEvent{
		Bucket:        "private",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "periodic-req",
		Sent:          100,
	})
	providers.mu.Unlock()

	deadline = time.Now().Add(2 * time.Second)
	for time.Now().Before(deadline) {
		row, err := mgr.GetDownload(context.Background(), 7, link.QID)
		if err == nil && row != nil && row.Released {
			break
		}
		time.Sleep(15 * time.Millisecond)
	}

	cancel()
	if err := <-done; !errors.Is(err, context.Canceled) {
		t.Fatalf("expected context.Canceled from Run, got %v", err)
	}

	row, err := mgr.GetDownload(context.Background(), 7, link.QID)
	if err != nil || !row.Released || row.ActualBytes != 100 {
		t.Fatalf("expected settled download after periodic Run, got %+v (err=%v)", row, err)
	}
}

func TestIssueAndEventEdgeCases(t *testing.T) {
	ctx := context.Background()
	mgr, providers, _ := setupDownloadsTest(t, EDownloadConfig{}, nil)

	// 1. 空文件拒绝签发
	providers.mu.Lock()
	providers.fileSize = 0
	providers.mu.Unlock()
	if _, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "zero", Channel: "web"}); err == nil {
		t.Fatal("expected error when issuing link for zero-byte object")
	}
	providers.mu.Lock()
	providers.fileSize = 100
	providers.mu.Unlock()

	link, err := mgr.Issue(ctx, EIssueRequest{UserID: 7, Resource: "book", ResourceID: "1", Channel: "web"})
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}

	// 2. 签名摘要或对象键不匹配的事件静默忽略，不扣费也不增加计数
	providers.appendEvents(
		EDownloadEvent{
			Bucket:        "private",
			Key:           "data/file",
			QID:           link.QID,
			SignatureHash: strings.Repeat("y", 64),
			RequestID:     "wrong-sig",
			Sent:          50,
		},
		EDownloadEvent{
			Bucket:        "private",
			Key:           "data/other",
			QID:           link.QID,
			SignatureHash: providers.sigHash,
			RequestID:     "wrong-key",
			Sent:          50,
		},
	)
	if err := mgr.Reconcile(ctx); err != nil {
		t.Fatalf("Reconcile mismatched events: %v", err)
	}
	row, _ := mgr.GetDownload(ctx, 7, link.QID)
	if row.ActualBytes != 0 || row.RequestCount != 0 || row.Released {
		t.Fatalf("mismatched events should be ignored: %+v", row)
	}

	// 3. 非法事件（bucket 不一致 / request_id 为空 / sent <= 0）返回错误
	providers.appendEvents(EDownloadEvent{
		Bucket:        "other-bucket",
		Key:           "data/file",
		QID:           link.QID,
		SignatureHash: providers.sigHash,
		RequestID:     "bad-bucket",
		Sent:          10,
	})
	if err := mgr.Reconcile(ctx); err == nil {
		t.Fatal("expected error on cross-bucket event")
	}
}

