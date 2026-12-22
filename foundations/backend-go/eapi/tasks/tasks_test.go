package tasks_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/gin-gonic/gin"
	"github.com/glebarez/sqlite"
	"github.com/hibiken/asynq"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/tasks"
)

type recordingEnqueuer struct {
	mu  sync.Mutex
	ids []string
	err error
}

func (r *recordingEnqueuer) Enqueue(_ context.Context, taskID string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.err != nil {
		return r.err
	}
	r.ids = append(r.ids, taskID)
	return nil
}

func (r *recordingEnqueuer) setErr(err error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.err = err
}

func (r *recordingEnqueuer) all() []string {
	r.mu.Lock()
	defer r.mu.Unlock()
	out := make([]string, len(r.ids))
	copy(out, r.ids)
	return out
}

func setupTasksTestEnv(t *testing.T) (*gorm.DB, *miniredis.Miniredis, *redis.Client, *tasks.ETaskRegistry, *recordingEnqueuer, *tasks.ETaskService) {
	t.Helper()
	gin.SetMode(gin.TestMode)

	dsn := filepath.Join(t.TempDir(), "tasks.db") + "?_pragma=busy_timeout(5000)&_pragma=journal_mode(WAL)"
	db, err := gorm.Open(sqlite.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("db.DB(): %v", err)
	}
	t.Cleanup(func() { _ = sqlDB.Close() })
	if err := tasks.AutoMigrate(db); err != nil {
		t.Fatalf("automigrate: %v", err)
	}

	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })

	reg := tasks.NewRegistry()
	enq := &recordingEnqueuer{}
	svc, err := tasks.NewService(tasks.ETaskServiceOptions{
		DB:       db,
		Redis:    rdb,
		Registry: reg,
		Enqueuer: enq,
	})
	if err != nil {
		t.Fatalf("new service: %v", err)
	}
	return db, mr, rdb, reg, enq, svc
}

func TestRegistryOperations(t *testing.T) {
	reg := tasks.NewRegistry()
	if err := reg.Register("b_task", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) { return nil, nil }); err != nil {
		t.Fatalf("register b_task: %v", err)
	}
	if err := reg.Register("a_task", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) { return nil, nil }); err != nil {
		t.Fatalf("register a_task: %v", err)
	}
	if err := reg.Register("a_task", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) { return nil, nil }); err == nil {
		t.Fatal("expected duplicate registration error")
	}
	if err := reg.Register("", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) { return nil, nil }); err == nil {
		t.Fatal("expected empty task type error")
	}
	if !reg.Has("a_task") || reg.Has("missing") {
		t.Fatal("unexpected Has results")
	}
	types := reg.Types()
	if len(types) != 2 || types[0] != "a_task" || types[1] != "b_task" {
		t.Fatalf("unexpected Types: %v", types)
	}
}

func TestCreateExecuteProgressAndLogs(t *testing.T) {
	ctx := context.Background()
	_, _, _, reg, enq, svc := setupTasksTestEnv(t)

	err := reg.Register("export_report", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		if tc.DB() == nil {
			t.Error("expected non-nil DB on context")
		}
		if err := tc.Log(ctx, "读取数据"); err != nil {
			return nil, err
		}
		if err := tc.UpdateProgress(ctx, -10, "起点"); err != nil {
			return nil, err
		}
		if err := tc.UpdateProgress(ctx, 150, "超出自动裁剪"); err != nil {
			return nil, err
		}
		if err := tc.UpdateProgress(ctx, 60, "处理中"); err != nil {
			return nil, err
		}
		return map[string]any{"rows": tc.Params["limit"]}, nil
	})
	if err != nil {
		t.Fatalf("register: %v", err)
	}

	created, err := svc.Create(ctx, "export_report", map[string]any{"limit": 42})
	if err != nil {
		t.Fatalf("create: %v", err)
	}
	if !strings.HasPrefix(created.ID, "task_") || len(created.ID) != 37 {
		t.Fatalf("unexpected task id format: %s", created.ID)
	}
	if len(enq.all()) != 1 || enq.all()[0] != created.ID {
		t.Fatalf("expected enqueued id %s, got %v", created.ID, enq.all())
	}

	if err := svc.ExecuteTask(ctx, created.ID); err != nil {
		t.Fatalf("execute: %v", err)
	}

	got, err := svc.Get(ctx, created.ID)
	if err != nil {
		t.Fatalf("get: %v", err)
	}
	view := got.ToView()
	if view.Status != tasks.StatusSuccess || view.Progress != 100 {
		t.Fatalf("expected success/100, got %s/%d", view.Status, view.Progress)
	}
	if view.Result["rows"] != float64(42) {
		t.Fatalf("unexpected result: %#v", view.Result)
	}
	for _, want := range []string{"任务已创建", "任务开始执行", "读取数据", "处理中", "任务执行成功"} {
		if !strings.Contains(view.Logs, want) {
			t.Fatalf("expected log %q in %q", want, view.Logs)
		}
	}
}

func TestCreateValidation(t *testing.T) {
	ctx := context.Background()
	_, _, _, reg, _, svc := setupTasksTestEnv(t)
	_ = reg.Register("ok_task", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) { return nil, nil })

	_, err := svc.Create(ctx, "unregistered", nil)
	e, ok := eapierrors.As(err)
	if !ok || e.HTTPStatus != http.StatusUnprocessableEntity || e.Code != tasks.CodeInvalidTaskType {
		t.Fatalf("expected 422 INVALID_TASK_TYPE, got %v", err)
	}

	tooMany := make(map[string]any, 51)
	for i := range 51 {
		tooMany[fmt.Sprintf("k%d", i)] = i
	}
	_, err = svc.Create(ctx, "ok_task", tooMany)
	e, ok = eapierrors.As(err)
	if !ok || e.HTTPStatus != http.StatusUnprocessableEntity || e.Code != eapierrors.CodeValidation {
		t.Fatalf("expected 422 VALIDATION_ERROR, got %v", err)
	}
}

func TestCancelAndRetryLifecycle(t *testing.T) {
	ctx := context.Background()
	_, mr, _, reg, enq, svc := setupTasksTestEnv(t)

	var handlerCalls atomic.Int32
	_ = reg.Register("cancellable", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		attempt := handlerCalls.Add(1)
		if attempt == 1 {
			// 模拟运行中取消，验证 IsCancelled 首次读 Redis 后走内存缓存
			if _, err := svc.Cancel(ctx, tc.TaskID); err != nil {
				return nil, err
			}
			cancelled, err := tc.IsCancelled(ctx)
			if err != nil || !cancelled {
				t.Errorf("expected running cancellation true, got %v %v", cancelled, err)
			}
			mr.Del("task_cancel:" + tc.TaskID)
			cached, err := tc.IsCancelled(ctx)
			if err != nil || !cached {
				t.Errorf("expected cached cancellation state")
			}
			return nil, nil
		}
		if attempt == 2 {
			return nil, errors.New("boom")
		}
		return "done", nil
	})

	// 1. Cancel pending task -> ExecuteTask 前置拦截，不调 handler，直接变为 canceled
	pendingTask, err := svc.Create(ctx, "cancellable", nil)
	if err != nil {
		t.Fatalf("create pending task: %v", err)
	}
	if _, err := svc.Cancel(ctx, pendingTask.ID); err != nil {
		t.Fatalf("cancel pending: %v", err)
	}
	if !mr.Exists("task_cancel:" + pendingTask.ID) {
		t.Fatal("expected cancel key in redis")
	}
	if ttl := mr.TTL("task_cancel:" + pendingTask.ID); ttl <= 0 {
		t.Fatalf("expected positive TTL, got %v", ttl)
	}
	if err := svc.ExecuteTask(ctx, pendingTask.ID); err != nil {
		t.Fatalf("execute canceled pending task: %v", err)
	}
	if handlerCalls.Load() != 0 {
		t.Fatalf("expected handler NOT called for pre-canceled pending task, got %d calls", handlerCalls.Load())
	}
	gotPending, _ := svc.Get(ctx, pendingTask.ID)
	if gotPending.Status != tasks.StatusCanceled {
		t.Fatalf("expected canceled, got %s", gotPending.Status)
	}

	// 2. Retry canceled task -> attempt 1 运行中取消 -> 变为 canceled
	retried1, err := svc.Retry(ctx, pendingTask.ID)
	if err != nil {
		t.Fatalf("retry canceled pending task: %v", err)
	}
	if retried1.Status != tasks.StatusPending || retried1.Progress != 0 || retried1.ResultJSON != "" {
		t.Fatalf("unexpected retried state: %+v", retried1)
	}
	if err := svc.ExecuteTask(ctx, pendingTask.ID); err != nil {
		t.Fatalf("execute running-cancel attempt 1: %v", err)
	}
	gotRunCancel, _ := svc.Get(ctx, pendingTask.ID)
	if gotRunCancel.Status != tasks.StatusCanceled {
		t.Fatalf("expected canceled after running cancel, got %s", gotRunCancel.Status)
	}

	// Cancel on terminal state -> 422 TASK_ALREADY_FINISHED
	_, err = svc.Cancel(ctx, pendingTask.ID)
	if e, ok := eapierrors.As(err); !ok || e.Code != tasks.CodeTaskAlreadyFinished {
		t.Fatalf("expected TASK_ALREADY_FINISHED, got %v", err)
	}

	// 3. Retry canceled task -> attempt 2 失败
	if _, err := svc.Retry(ctx, pendingTask.ID); err != nil {
		t.Fatalf("retry canceled: %v", err)
	}
	if err := svc.ExecuteTask(ctx, pendingTask.ID); err == nil {
		t.Fatal("expected failure on attempt 2")
	}
	failedTask, _ := svc.Get(ctx, pendingTask.ID)
	if failedTask.Status != tasks.StatusFailed || !strings.Contains(failedTask.ResultJSON, "boom") {
		t.Fatalf("expected failed with boom, got %+v", failedTask)
	}

	// 4. Retry failed task -> attempt 3 成功
	if _, err := svc.Retry(ctx, pendingTask.ID); err != nil {
		t.Fatalf("retry failed: %v", err)
	}
	if err := svc.ExecuteTask(ctx, pendingTask.ID); err != nil {
		t.Fatalf("execute attempt 3: %v", err)
	}
	doneTask, _ := svc.Get(ctx, pendingTask.ID)
	if doneTask.Status != tasks.StatusSuccess || doneTask.ToView().Result["result"] != "done" {
		t.Fatalf("expected success with done, got %+v", doneTask.ToView())
	}

	// 5. Retry succeeded task -> 422 TASK_NOT_RETRYABLE
	_, err = svc.Retry(ctx, pendingTask.ID)
	if e, ok := eapierrors.As(err); !ok || e.Code != tasks.CodeTaskNotRetryable {
		t.Fatalf("expected TASK_NOT_RETRYABLE, got %v", err)
	}
	if len(enq.all()) != 4 {
		t.Fatalf("expected 4 enqueues (create + 3 retries), got %d", len(enq.all()))
	}
}

func TestRecoverPendingAndWorkerMux(t *testing.T) {
	ctx := context.Background()
	db, _, rdb, reg, enq, svc := setupTasksTestEnv(t)

	_ = reg.Register("job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		return map[string]any{"ok": true}, nil
	})

	t1, _ := svc.Create(ctx, "job", nil)
	t2, _ := svc.Create(ctx, "job", nil)
	t3, _ := svc.Create(ctx, "job", nil)
	db.Model(&tasks.ETask{}).Where("id = ?", t2.ID).Update("status", tasks.StatusRunning)
	db.Model(&tasks.ETask{}).Where("id = ?", t3.ID).Update("status", tasks.StatusSuccess)

	before := len(enq.all())
	count, err := svc.RecoverPending(ctx)
	if err != nil {
		t.Fatalf("recover pending: %v", err)
	}
	if count != 2 || len(enq.all()) != before+2 {
		t.Fatalf("expected 2 recovered tasks, got count=%d total=%d", count, len(enq.all()))
	}
	got2, _ := svc.Get(ctx, t2.ID)
	if got2.Status != tasks.StatusPending || !strings.Contains(got2.Logs, "Worker 重启") {
		t.Fatalf("expected running task reset to pending with log, got %+v", got2)
	}

	worker, err := tasks.NewWorker(tasks.ETaskWorkerOptions{
		RedisClient: rdb,
		Service:     svc,
	})
	if err != nil {
		t.Fatalf("new worker: %v", err)
	}
	payload, _ := json.Marshal(tasks.ETaskPayload{TaskID: t1.ID})
	if err := worker.ServeMux().ProcessTask(ctx, asynq.NewTask(tasks.AsynqTaskType, payload)); err != nil {
		t.Fatalf("worker mux process task: %v", err)
	}
	got1, _ := svc.Get(ctx, t1.ID)
	if got1.Status != tasks.StatusSuccess {
		t.Fatalf("expected t1 success via worker mux, got %s", got1.Status)
	}
}

func TestTasksHTTPHandlers(t *testing.T) {
	_, _, _, reg, _, svc := setupTasksTestEnv(t)
	_ = reg.Register("sync_data", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		return map[string]any{"synced": true}, nil
	})

	router := gin.New()
	tasks.RegisterRoutes(router.Group("/api"), svc)

	// POST /api/tasks
	body := bytes.NewBufferString(`{"task_type":"sync_data","params":{"source":"crm"}}`)
	req := httptest.NewRequest(http.MethodPost, "/api/tasks", body)
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 on create, got %d: %s", w.Code, w.Body.String())
	}
	var createResp response.EResponse[tasks.ETaskView]
	if err := json.Unmarshal(w.Body.Bytes(), &createResp); err != nil {
		t.Fatalf("decode create resp: %v", err)
	}
	taskID := createResp.Data.ID

	// GET /api/tasks/:task_id
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/tasks/"+taskID, nil))
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 on get, got %d", w.Code)
	}

	// GET /api/tasks/missing -> 404
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/tasks/missing", nil))
	if w.Code != http.StatusNotFound {
		t.Fatalf("expected 404 on missing task, got %d", w.Code)
	}

	// GET /api/tasks?status=pending&task_type=sync_data
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/api/tasks?page=1&page_size=10&status=pending&task_type=sync_data", nil))
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 on list, got %d: %s", w.Code, w.Body.String())
	}
	var listResp response.EResponse[response.EPageData[tasks.ETaskView]]
	if err := json.Unmarshal(w.Body.Bytes(), &listResp); err != nil {
		t.Fatalf("decode list resp: %v", err)
	}
	if listResp.Data.Total != 1 || len(listResp.Data.Items) != 1 {
		t.Fatalf("unexpected page data: %+v", listResp.Data)
	}

	// POST /api/tasks/:task_id/cancel
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodPost, "/api/tasks/"+taskID+"/cancel", nil))
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 on cancel, got %d: %s", w.Code, w.Body.String())
	}

	// Execute pre-canceled task -> status becomes canceled -> retry via HTTP returns 200
	if err := svc.ExecuteTask(context.Background(), taskID); err != nil {
		t.Fatalf("execute canceled task: %v", err)
	}
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodPost, "/api/tasks/"+taskID+"/retry", nil))
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 on retry canceled task, got %d: %s", w.Code, w.Body.String())
	}
	// Execute retried task -> success -> retry returns 422 TASK_NOT_RETRYABLE
	if err := svc.ExecuteTask(context.Background(), taskID); err != nil {
		t.Fatalf("execute retried task: %v", err)
	}
	w = httptest.NewRecorder()
	router.ServeHTTP(w, httptest.NewRequest(http.MethodPost, "/api/tasks/"+taskID+"/retry", nil))
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("expected 422 on retry succeeded task, got %d: %s", w.Code, w.Body.String())
	}
}

func TestExecuteTaskDeduplicationAndConcurrency(t *testing.T) {
	ctx := context.Background()
	_, _, _, reg, _, svc := setupTasksTestEnv(t)

	var execCount atomic.Int32
	started := make(chan struct{})
	release := make(chan struct{})
	_ = reg.Register("once_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		if execCount.Add(1) == 1 {
			close(started)
			<-release
		}
		return map[string]any{"done": true}, nil
	})

	task, err := svc.Create(ctx, "once_job", nil)
	if err != nil {
		t.Fatalf("create: %v", err)
	}

	const workers = 10
	var wg sync.WaitGroup
	errCh := make(chan error, workers)
	for range workers {
		wg.Add(1)
		go func() {
			defer wg.Done()
			errCh <- svc.ExecuteTask(ctx, task.ID)
		}()
	}

	<-started
	close(release)
	wg.Wait()
	close(errCh)

	for err := range errCh {
		if err != nil {
			t.Fatalf("unexpected ExecuteTask error: %v", err)
		}
	}
	if execCount.Load() != 1 {
		t.Fatalf("expected handler executed exactly once, got %d", execCount.Load())
	}

	// 终态后再次调用 ExecuteTask 也不得重复执行
	if err := svc.ExecuteTask(ctx, task.ID); err != nil {
		t.Fatalf("second ExecuteTask on finished task returned error: %v", err)
	}
	if execCount.Load() != 1 {
		t.Fatalf("expected handler still executed once after replay, got %d", execCount.Load())
	}
}

func TestCreateAndRetryEnqueueFailureMarksFailed(t *testing.T) {
	ctx := context.Background()
	db, _, _, reg, enq, svc := setupTasksTestEnv(t)

	_ = reg.Register("enq_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		return nil, errors.New("fail first")
	})

	// Create 时 Enqueue 失败：返回错误且 DB 记录为 failed，不残留 pending
	enq.setErr(errors.New("redis down"))
	if _, err := svc.Create(ctx, "enq_job", nil); err == nil {
		t.Fatal("expected error when Create enqueue fails")
	}
	var all []tasks.ETask
	if err := db.Find(&all).Error; err != nil {
		t.Fatalf("query tasks: %v", err)
	}
	if len(all) != 1 || all[0].Status != tasks.StatusFailed {
		t.Fatalf("expected failed record without orphan pending, got %+v", all)
	}
	if !strings.Contains(all[0].Logs, "任务入队失败") {
		t.Fatalf("expected enqueue failure reason in logs, got %q", all[0].Logs)
	}

	// Retry 时 Enqueue 失败：同样回写为 failed，不残留 pending
	if _, err := svc.Retry(ctx, all[0].ID); err == nil {
		t.Fatal("expected error when Retry enqueue fails")
	}
	got, err := svc.Get(ctx, all[0].ID)
	if err != nil {
		t.Fatalf("get task: %v", err)
	}
	if got.Status != tasks.StatusFailed {
		t.Fatalf("expected failed after retry enqueue failure, got %s", got.Status)
	}
}

func TestConcurrentRetryOnlyOneSucceeds(t *testing.T) {
	ctx := context.Background()
	_, _, _, reg, enq, svc := setupTasksTestEnv(t)

	_ = reg.Register("fail_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		return nil, errors.New("boom")
	})

	task, err := svc.Create(ctx, "fail_job", nil)
	if err != nil {
		t.Fatalf("create: %v", err)
	}
	if err := svc.ExecuteTask(ctx, task.ID); err == nil {
		t.Fatal("expected task execution failure")
	}

	const concurrency = 10
	var okCount atomic.Int32
	var notRetryableCount atomic.Int32
	var wg sync.WaitGroup
	for range concurrency {
		wg.Add(1)
		go func() {
			defer wg.Done()
			_, retryErr := svc.Retry(ctx, task.ID)
			if retryErr == nil {
				okCount.Add(1)
				return
			}
			if e, ok := eapierrors.As(retryErr); ok && e.HTTPStatus == http.StatusUnprocessableEntity && e.Code == tasks.CodeTaskNotRetryable {
				notRetryableCount.Add(1)
				return
			}
			t.Errorf("unexpected retry error: %v", retryErr)
		}()
	}
	wg.Wait()

	if okCount.Load() != 1 || notRetryableCount.Load() != concurrency-1 {
		t.Fatalf("expected 1 success and %d TASK_NOT_RETRYABLE, got ok=%d notRetryable=%d",
			concurrency-1, okCount.Load(), notRetryableCount.Load())
	}
	if len(enq.all()) != 2 {
		t.Fatalf("expected exactly 2 enqueues (create + 1 retry), got %d", len(enq.all()))
	}
}

func TestConcurrentLogsAtomicAppend(t *testing.T) {
	ctx := context.Background()
	_, _, _, reg, _, svc := setupTasksTestEnv(t)

	const totalLogs = 20
	_ = reg.Register("log_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		var wg sync.WaitGroup
		errCh := make(chan error, totalLogs)
		for i := range totalLogs {
			wg.Add(1)
			go func(idx int) {
				defer wg.Done()
				errCh <- tc.Log(ctx, fmt.Sprintf("concurrent-line-%02d", idx))
			}(i)
		}
		wg.Wait()
		close(errCh)
		for err := range errCh {
			if err != nil {
				return nil, err
			}
		}
		return map[string]any{"logged": totalLogs}, nil
	})

	task, err := svc.Create(ctx, "log_job", nil)
	if err != nil {
		t.Fatalf("create: %v", err)
	}
	if err := svc.ExecuteTask(ctx, task.ID); err != nil {
		t.Fatalf("execute: %v", err)
	}

	got, err := svc.Get(ctx, task.ID)
	if err != nil {
		t.Fatalf("get: %v", err)
	}
	for i := range totalLogs {
		needle := fmt.Sprintf("concurrent-line-%02d", i)
		if !strings.Contains(got.Logs, needle) {
			t.Fatalf("missing log line %q in logs:\n%s", needle, got.Logs)
		}
	}
}

func TestAsynqWorkerFailureAndRetryEndToEnd(t *testing.T) {
	ctx := context.Background()
	db, _, rdb, _, _, _ := setupTasksTestEnv(t)

	client := asynq.NewClientFromRedisClient(rdb)
	t.Cleanup(func() { _ = client.Close() })

	var attempts atomic.Int32
	reg := tasks.NewRegistry()
	if err := reg.Register("flaky_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		n := attempts.Add(1)
		if n == 1 {
			return nil, errors.New("transient failure")
		}
		return map[string]any{"attempt": n}, nil
	}); err != nil {
		t.Fatalf("Register: %v", err)
	}

	// 阻塞 ErrorHandler 以精确覆盖「ExecuteTask 已落库 failed，但 asynq markAsDone 尚未执行」的窗口，
	// 验证此时立即调用 Retry 不会被残留状态或队列去重静默吞掉。
	errHandlerStarted := make(chan struct{})
	releaseErrHandler := make(chan struct{})
	var closeErrHandlerOnce sync.Once

	enq := tasks.NewAsynqEnqueuer(client)
	svc, err := tasks.NewService(tasks.ETaskServiceOptions{
		DB:       db,
		Redis:    rdb,
		Registry: reg,
		Enqueuer: enq,
	})
	if err != nil {
		t.Fatalf("NewService: %v", err)
	}

	worker, err := tasks.NewWorker(tasks.ETaskWorkerOptions{
		RedisClient: rdb,
		Config: asynq.Config{
			Concurrency:       1,
			TaskCheckInterval: 20 * time.Millisecond,
			ErrorHandler: asynq.ErrorHandlerFunc(func(ctx context.Context, task *asynq.Task, err error) {
				select {
				case <-errHandlerStarted:
				default:
					close(errHandlerStarted)
				}
				<-releaseErrHandler
			}),
		},
		Service: svc,
	})
	if err != nil {
		t.Fatalf("NewWorker: %v", err)
	}
	if err := worker.Start(ctx); err != nil {
		t.Fatalf("worker Start: %v", err)
	}
	t.Cleanup(func() {
		closeErrHandlerOnce.Do(func() { close(releaseErrHandler) })
		worker.Shutdown()
	})

	created, err := svc.Create(ctx, "flaky_job", nil)
	if err != nil {
		t.Fatalf("Create: %v", err)
	}

	waitForStatus := func(want tasks.ETaskStatus) *tasks.ETask {
		t.Helper()
		deadline := time.Now().Add(5 * time.Second)
		for time.Now().Before(deadline) {
			got, err := svc.Get(ctx, created.ID)
			if err == nil && got.Status == want {
				return got
			}
			time.Sleep(25 * time.Millisecond)
		}
		got, _ := svc.Get(ctx, created.ID)
		t.Fatalf("timed out waiting for status %q, current=%+v", want, got)
		return nil
	}

	failed := waitForStatus(tasks.StatusFailed)
	if !strings.Contains(failed.Logs, "transient failure") {
		t.Fatalf("expected failure reason in task logs, got: %q", failed.Logs)
	}

	select {
	case <-errHandlerStarted:
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for asynq ErrorHandler to start")
	}

	// 在 ErrorHandler 阻塞（markAsDone 尚未执行）窗口内立即调用 Retry，必须成功入队。
	if _, err := svc.Retry(ctx, created.ID); err != nil {
		t.Fatalf("Retry during ErrorHandler window: %v", err)
	}
	closeErrHandlerOnce.Do(func() { close(releaseErrHandler) })

	succeeded := waitForStatus(tasks.StatusSuccess)
	if attempts.Load() != 2 {
		t.Fatalf("expected 2 total attempts across initial + retry, got %d", attempts.Load())
	}
	if succeeded.Progress != 100 || !strings.Contains(succeeded.ResultJSON, `"attempt":2`) {
		t.Fatalf("unexpected succeeded task: %+v", succeeded)
	}

	// 等待队列全部空闲（Active == 0 && Pending == 0），再验证 RevokeTask 未将失败任务归档。
	inspector := asynq.NewInspectorFromRedisClient(rdb)
	t.Cleanup(func() { _ = inspector.Close() })
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		qinfo, err := inspector.GetQueueInfo("default")
		if err == nil && qinfo.Active == 0 && qinfo.Pending == 0 {
			if qinfo.Archived != 0 {
				t.Fatalf("failed task must not be archived into asynq, got archived=%d", qinfo.Archived)
			}
			return
		}
		time.Sleep(25 * time.Millisecond)
	}
	qinfo, _ := inspector.GetQueueInfo("default")
	t.Fatalf("timed out waiting for asynq queue to drain, qinfo=%+v", qinfo)
}

func TestAsynqWorkerCrashRecoverPendingEndToEnd(t *testing.T) {
	ctx := context.Background()
	db, _, rdb, _, _, _ := setupTasksTestEnv(t)

	client := asynq.NewClientFromRedisClient(rdb)
	t.Cleanup(func() { _ = client.Close() })

	var attempts atomic.Int32
	attempt1Started := make(chan struct{})
	unblockAttempt1 := make(chan struct{})
	attempt1Exited := make(chan struct{})
	var unblockOnce sync.Once
	t.Cleanup(func() {
		unblockOnce.Do(func() { close(unblockAttempt1) })
		select {
		case <-attempt1Exited:
		case <-time.After(3 * time.Second):
		}
	})

	reg := tasks.NewRegistry()
	if err := reg.Register("crash_recover_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		n := attempts.Add(1)
		if n == 1 {
			close(attempt1Started)
			<-unblockAttempt1
			close(attempt1Exited)
			return nil, errors.New("abandoned worker")
		}
		return map[string]any{"recovered_attempt": n}, nil
	}); err != nil {
		t.Fatalf("Register: %v", err)
	}

	enq := tasks.NewAsynqEnqueuer(client)
	svc, err := tasks.NewService(tasks.ETaskServiceOptions{
		DB:       db,
		Redis:    rdb,
		Registry: reg,
		Enqueuer: enq,
	})
	if err != nil {
		t.Fatalf("NewService: %v", err)
	}

	// Worker 1 模拟异常驻留（相当于 SIGKILL/OOM 后 Redis 仍保留 active 任务与 DB running 状态）。
	worker1, err := tasks.NewWorker(tasks.ETaskWorkerOptions{
		RedisClient: rdb,
		Config: asynq.Config{
			Concurrency:       1,
			TaskCheckInterval: 20 * time.Millisecond,
			ShutdownTimeout:   500 * time.Millisecond,
		},
		Service: svc,
	})
	if err != nil {
		t.Fatalf("NewWorker worker1: %v", err)
	}
	if err := worker1.Start(ctx); err != nil {
		t.Fatalf("worker1 Start: %v", err)
	}
	var shutdownWorker1Once sync.Once
	shutdownWorker1 := func() {
		unblockOnce.Do(func() { close(unblockAttempt1) })
		shutdownWorker1Once.Do(worker1.Shutdown)
	}
	t.Cleanup(shutdownWorker1)

	created, err := svc.Create(ctx, "crash_recover_job", nil)
	if err != nil {
		t.Fatalf("Create: %v", err)
	}

	select {
	case <-attempt1Started:
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for worker1 to start attempt 1")
	}

	inspector := asynq.NewInspectorFromRedisClient(rdb)
	t.Cleanup(func() { _ = inspector.Close() })
	qinfo, err := inspector.GetQueueInfo("default")
	if err != nil {
		t.Fatalf("GetQueueInfo: %v", err)
	}
	if qinfo.Active != 1 {
		t.Fatalf("expected 1 lingering active task before recovery, got %+v", qinfo)
	}

	// Worker 2 启动时自动执行 RecoverPending（running -> pending 并重新入队）并消费恢复后的任务。
	worker2, err := tasks.NewWorker(tasks.ETaskWorkerOptions{
		RedisClient: rdb,
		Config: asynq.Config{
			Concurrency:       1,
			TaskCheckInterval: 20 * time.Millisecond,
		},
		Service: svc,
	})
	if err != nil {
		t.Fatalf("NewWorker worker2: %v", err)
	}
	if err := worker2.Start(ctx); err != nil {
		t.Fatalf("worker2 Start: %v", err)
	}
	t.Cleanup(worker2.Shutdown)

	deadline := time.Now().Add(5 * time.Second)
	var recovered *tasks.ETask
	for time.Now().Before(deadline) {
		got, err := svc.Get(ctx, created.ID)
		if err == nil && got.Status == tasks.StatusSuccess {
			recovered = got
			break
		}
		time.Sleep(25 * time.Millisecond)
	}
	if recovered == nil {
		got, _ := svc.Get(ctx, created.ID)
		t.Fatalf("timed out waiting for recovered task success, current=%+v", got)
	}
	if attempts.Load() != 2 {
		t.Fatalf("expected 2 attempts across crash + recovery, got %d", attempts.Load())
	}
	if !strings.Contains(recovered.ResultJSON, `"recovered_attempt":2`) {
		t.Fatalf("unexpected recovered result: %s", recovered.ResultJSON)
	}

	// 旧 Worker 僵尸协程最终失败返回时，不得覆写已成功的任务终态。
	shutdownWorker1()
	finalTask, err := svc.Get(ctx, created.ID)
	if err != nil {
		t.Fatalf("Get after zombie worker exit: %v", err)
	}
	if finalTask.Status != tasks.StatusSuccess {
		t.Fatalf("zombie worker must not overwrite terminal status success, got %+v", finalTask)
	}
}

func TestAsynqWorkerTimeoutAndRetryEndToEnd(t *testing.T) {
	ctx := context.Background()
	db, _, rdb, _, _, _ := setupTasksTestEnv(t)

	client := asynq.NewClientFromRedisClient(rdb)
	t.Cleanup(func() { _ = client.Close() })

	var attempts atomic.Int32
	reg := tasks.NewRegistry()
	if err := reg.Register("timeout_job", func(ctx context.Context, tc *tasks.ETaskContext) (any, error) {
		n := attempts.Add(1)
		if n == 1 {
			<-ctx.Done()
			return nil, ctx.Err()
		}
		return map[string]any{"attempt": n}, nil
	}); err != nil {
		t.Fatalf("Register: %v", err)
	}

	enq := tasks.NewAsynqEnqueuer(client, asynq.Timeout(1*time.Second))
	svc, err := tasks.NewService(tasks.ETaskServiceOptions{
		DB:       db,
		Redis:    rdb,
		Registry: reg,
		Enqueuer: enq,
	})
	if err != nil {
		t.Fatalf("NewService: %v", err)
	}

	worker, err := tasks.NewWorker(tasks.ETaskWorkerOptions{
		RedisClient: rdb,
		Config: asynq.Config{
			Concurrency:       1,
			TaskCheckInterval: 20 * time.Millisecond,
		},
		Service: svc,
	})
	if err != nil {
		t.Fatalf("NewWorker: %v", err)
	}
	if err := worker.Start(ctx); err != nil {
		t.Fatalf("worker Start: %v", err)
	}
	t.Cleanup(worker.Shutdown)

	created, err := svc.Create(ctx, "timeout_job", nil)
	if err != nil {
		t.Fatalf("Create: %v", err)
	}

	waitForStatus := func(want tasks.ETaskStatus) *tasks.ETask {
		t.Helper()
		deadline := time.Now().Add(5 * time.Second)
		for time.Now().Before(deadline) {
			got, err := svc.Get(ctx, created.ID)
			if err == nil && got.Status == want {
				return got
			}
			time.Sleep(25 * time.Millisecond)
		}
		got, _ := svc.Get(ctx, created.ID)
		t.Fatalf("timed out waiting for status %q, current=%+v", want, got)
		return nil
	}

	waitForStatus(tasks.StatusFailed)

	// 等待 asynq 超时分支处理完毕（Active == 0）后立即 Retry，必须不被归档记录阻塞。
	inspector := asynq.NewInspectorFromRedisClient(rdb)
	t.Cleanup(func() { _ = inspector.Close() })
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		qinfo, err := inspector.GetQueueInfo("default")
		if err == nil && qinfo.Active == 0 {
			break
		}
		time.Sleep(25 * time.Millisecond)
	}

	if _, err := svc.Retry(ctx, created.ID); err != nil {
		t.Fatalf("Retry after timeout: %v", err)
	}
	succeeded := waitForStatus(tasks.StatusSuccess)
	if attempts.Load() != 2 {
		t.Fatalf("expected 2 attempts across timeout + retry, got %d", attempts.Load())
	}
	if succeeded.Progress != 100 || !strings.Contains(succeeded.ResultJSON, `"attempt":2`) {
		t.Fatalf("unexpected succeeded task after timeout retry: %+v", succeeded)
	}
}
