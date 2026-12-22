package notify_test

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/hmac"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/asn1"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/glebarez/sqlite"
	"github.com/golang-jwt/jwt/v5"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/notify"
)

func TestAppearanceAndFieldsValidationAndRender(t *testing.T) {
	// Valid appearance
	app := notify.ENotificationAppearance{
		Username:  notify.StringPtr("AlertBot"),
		AvatarURL: notify.StringPtr("https://cdn.example.com/avatar.png"),
	}
	if err := app.Validate(); err != nil {
		t.Fatalf("expected valid appearance, got %v", err)
	}

	// Control char username rejected
	badUser := notify.ENotificationAppearance{Username: notify.StringPtr("bad\nname")}
	if err := badUser.Validate(); err == nil {
		t.Fatal("expected control char username rejected")
	}

	// Non-HTTPS or userinfo avatar rejected
	for _, raw := range []string{"http://example.com/a.png", "https://user:pass@example.com/a.png"} {
		badAvatar := notify.ENotificationAppearance{AvatarURL: notify.StringPtr(raw)}
		if err := badAvatar.Validate(); err == nil {
			t.Fatalf("expected avatar %q rejected", raw)
		}
	}

	// Fields validation & UTF-8 byte budget truncation
	fields := []notify.ENotificationField{
		{Label: "应用", Value: "测试产品"},
		{Label: "描述", Value: strings.Repeat("中文", 30)},
		{Label: "尾项", Value: "会被省略"},
	}
	out, err := notify.RenderNotificationFields(fields, 60)
	if err != nil {
		t.Fatalf("render fields: %v", err)
	}
	if len(out) > 60 {
		t.Fatalf("expected UTF-8 byte length <= 60, got %d (%q)", len(out), out)
	}
	if !strings.Contains(out, "[已省略]") {
		t.Fatalf("expected omitted marker in %q", out)
	}

	// More than 8 fields rejected
	nine := make([]notify.ENotificationField, 9)
	for i := range nine {
		nine[i] = notify.ENotificationField{Label: "k", Value: "v"}
	}
	if _, err := notify.RenderNotificationFields(nine, 1000); err == nil {
		t.Fatal("expected error for >8 fields")
	}
}

func TestNotifierDiscordWeComAndRedirectRejection(t *testing.T) {
	ctx := context.Background()

	var discordPayload map[string]any
	var discordQuery string
	var wecomPayload map[string]any
	var mu sync.Mutex

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.HasPrefix(r.URL.Path, "/api/webhooks/123456/tok_ok"):
			mu.Lock()
			discordQuery = r.URL.RawQuery
			_ = json.NewDecoder(r.Body).Decode(&discordPayload)
			mu.Unlock()
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"id":"9988776655"}`))
		case strings.HasPrefix(r.URL.Path, "/api/webhooks/123456/tok_redirect"):
			http.Redirect(w, r, "https://evil.example.com", http.StatusFound)
		case r.URL.Path == "/cgi-bin/webhook/send":
			mu.Lock()
			_ = json.NewDecoder(r.Body).Decode(&wecomPayload)
			mu.Unlock()
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"errcode":0,"errmsg":"ok"}`))
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer srv.Close()

	notifier, err := notify.NewNotifier(notify.ENotificationConfig{
		Targets: map[string]string{
			"discord_ok":  srv.URL + "/api/webhooks/123456/tok_ok",
			"discord_red": srv.URL + "/api/webhooks/123456/tok_redirect",
			"wecom_ok":    srv.URL + "/cgi-bin/webhook/send?key=k123",
		},
		TimeoutSeconds: 5,
		Appearance: notify.ENotificationAppearance{
			Username: notify.StringPtr("DWY Notifier"),
		},
	}, notify.ENotifierOptions{
		HTTPClient:               srv.Client(),
		AllowInsecureHTTPForTest: true,
	})
	if err != nil {
		t.Fatalf("new notifier: %v", err)
	}

	if fp, ok := notifier.TargetFingerprint("discord_ok"); !ok || len(fp) != 64 {
		t.Fatalf("expected 64-char sha256 fingerprint, got %q %v", fp, ok)
	}

	res, err := notifier.Send(ctx, "hello body", notify.ESendOptions{Title: "Alert"})
	if err != nil {
		t.Fatalf("send: %v", err)
	}
	if res.Success() {
		t.Fatal("expected partial failure due to redirect target")
	}
	if len(res.Succeeded()) != 2 || len(res.Failed()) != 1 || res.Failed()[0] != "discord_red" {
		t.Fatalf("unexpected result summary: succeeded=%v failed=%v", res.Succeeded(), res.Failed())
	}

	for _, d := range res.Deliveries {
		switch d.Target {
		case "discord_ok":
			if !d.Success || d.MessageID != "9988776655" {
				t.Fatalf("unexpected discord_ok delivery: %+v", d)
			}
		case "discord_red":
			if d.Success || d.ErrorCode != "redirect_rejected" || !d.Permanent {
				t.Fatalf("expected permanent redirect_rejected, got %+v", d)
			}
		case "wecom_ok":
			if !d.Success {
				t.Fatalf("expected wecom_ok success, got %+v", d)
			}
		}
	}

	// Verify Discord security flags & query
	if !strings.Contains(discordQuery, "wait=true") {
		t.Fatalf("expected wait=true in discord query, got %q", discordQuery)
	}
	if flags, _ := discordPayload["flags"].(float64); int(flags)&4 == 0 {
		t.Fatalf("expected discord flags |= 4, got %#v", discordPayload["flags"])
	}
	if am, ok := discordPayload["allowed_mentions"].(map[string]any); !ok || len(am["parse"].([]any)) != 0 {
		t.Fatalf("expected empty allowed_mentions.parse, got %#v", discordPayload["allowed_mentions"])
	}
	if wecomPayload["msgtype"] != "text" {
		t.Fatalf("expected wecom msgtype=text, got %#v", wecomPayload)
	}
}

func TestRelayMemoryReceiptStoreAndRetryOnlyFailedTarget(t *testing.T) {
	ctx := context.Background()
	var failSecond atomic.Bool
	failSecond.Store(true)
	var firstCalls, secondCalls atomic.Int32

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.Contains(r.URL.Path, "tok_1"):
			firstCalls.Add(1)
			_, _ = w.Write([]byte(`{"id":"111"}`))
		case strings.Contains(r.URL.Path, "tok_2"):
			secondCalls.Add(1)
			if failSecond.Load() {
				w.WriteHeader(http.StatusInternalServerError)
				return
			}
			_, _ = w.Write([]byte(`{"id":"222"}`))
		}
	}))
	defer srv.Close()

	notifier, err := notify.NewNotifier(notify.ENotificationConfig{
		Targets: map[string]string{
			"t1": srv.URL + "/api/webhooks/1/tok_1",
			"t2": srv.URL + "/api/webhooks/2/tok_2",
		},
		Appearance: notify.ENotificationAppearance{Username: notify.StringPtr("Bot")},
	}, notify.ENotifierOptions{
		HTTPClient:               srv.Client(),
		AllowInsecureHTTPForTest: true,
	})
	if err != nil {
		t.Fatalf("new notifier: %v", err)
	}

	store, err := notify.NewMemoryReceiptStore(2)
	if err != nil {
		t.Fatalf("new store: %v", err)
	}
	relay, err := notify.NewNotificationRelay(notifier, store, nil)
	if err != nil {
		t.Fatalf("new relay: %v", err)
	}

	ev := notify.ENotificationEvent{
		Source:    "resend",
		Scope:     "app1",
		EventID:   "ev_1",
		EventType: "email.sent",
		Content:   "msg",
	}

	// First attempt: t1 succeeds, t2 fails -> returns error
	if _, err := relay.Handle(ctx, ev); err == nil {
		t.Fatal("expected error when t2 fails")
	}
	if firstCalls.Load() != 1 || secondCalls.Load() != 1 {
		t.Fatalf("expected 1 call each, got %d/%d", firstCalls.Load(), secondCalls.Load())
	}

	// Second attempt with t2 healed: t1 is deduplicated, only t2 is retried
	failSecond.Store(false)
	accepted, err := relay.Handle(ctx, ev)
	if err != nil || !accepted {
		t.Fatalf("expected second attempt accepted=true, err=nil; got %v %v", accepted, err)
	}
	if firstCalls.Load() != 1 || secondCalls.Load() != 2 {
		t.Fatalf("expected t1 not re-sent (1), t2 retried (2), got %d/%d", firstCalls.Load(), secondCalls.Load())
	}

	// Third attempt: fully duplicate -> accepted=false
	accepted, err = relay.Handle(ctx, ev)
	if err != nil || accepted {
		t.Fatalf("expected duplicate accepted=false, got %v %v", accepted, err)
	}
}

func TestGORMDeliveryQueueLifecycleAndFingerprintGuard(t *testing.T) {
	ctx := context.Background()
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}

	var mode atomic.Int32 // 0=500 fail, 1=200 ok
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if mode.Load() == 0 {
			w.WriteHeader(http.StatusInternalServerError)
			return
		}
		_, _ = w.Write([]byte(`{"id":"55555"}`))
	}))
	defer srv.Close()

	now := time.Unix(1_700_000_000, 0)
	clock := func() time.Time { return now }

	notifier, err := notify.NewNotifier(notify.ENotificationConfig{
		Targets:    map[string]string{"ops": srv.URL + "/api/webhooks/100/tok_a"},
		Appearance: notify.ENotificationAppearance{Username: notify.StringPtr("Ops")},
	}, notify.ENotifierOptions{
		HTTPClient:               srv.Client(),
		AllowInsecureHTTPForTest: true,
	})
	if err != nil {
		t.Fatalf("new notifier: %v", err)
	}

	queue, err := notify.NewGORMDeliveryQueue(notify.EGORMDeliveryQueueOptions{
		DB:       db,
		Source:   "resend",
		Notifier: notifier,
		Policy: notify.EDeliveryPolicy{
			MaxAttempts:     2,
			BatchSize:       10,
			LeaseSeconds:    60,
			PollInterval:    time.Millisecond * 20,
			RetryCapSeconds: 10,
		},
		Clock: clock,
	})
	if err != nil {
		t.Fatalf("new queue: %v", err)
	}
	if err := queue.AutoMigrate(); err != nil {
		t.Fatalf("automigrate: %v", err)
	}

	// Idempotent enqueue
	ok1, err := queue.Enqueue(ctx, "app1", "evt1", "email.sent", "hello queue", nil)
	if err != nil || !ok1 {
		t.Fatalf("first enqueue failed: %v %v", ok1, err)
	}
	ok2, err := queue.Enqueue(ctx, "app1", "evt1", "email.sent", "hello queue", nil)
	if err != nil || ok2 {
		t.Fatalf("duplicate enqueue expected false/nil, got %v %v", ok2, err)
	}

	// Attempt 1 fails -> status=retry
	sent, err := queue.ProcessPending(ctx)
	if err != nil || sent != 0 {
		t.Fatalf("attempt 1 expected 0 sent, got %d %v", sent, err)
	}
	rec, _ := queue.GetRecord(ctx, "app1", "evt1")
	if rec.Status != notify.DeliveryStatusRetry || rec.Attempts != 1 {
		t.Fatalf("expected retry/1, got %s/%d", rec.Status, rec.Attempts)
	}

	// Advance clock past backoff -> Attempt 2 fails -> status=dead (MaxAttempts=2)
	now = now.Add(30 * time.Second)
	_, err = queue.ProcessPending(ctx)
	if err != nil {
		t.Fatalf("attempt 2: %v", err)
	}
	rec, _ = queue.GetRecord(ctx, "app1", "evt1")
	if rec.Status != notify.DeliveryStatusDead || rec.Attempts != 2 {
		t.Fatalf("expected dead/2, got %s/%d", rec.Status, rec.Attempts)
	}

	// Requeue dead target -> heal upstream -> sent!
	requeued, err := queue.RequeueFailed(ctx, "app1", "evt1", []string{"ops"})
	if err != nil || !requeued {
		t.Fatalf("requeue failed: %v %v", requeued, err)
	}
	mode.Store(1)
	sent, err = queue.ProcessPending(ctx)
	if err != nil || sent != 1 {
		t.Fatalf("expected 1 sent after requeue, got %d %v", sent, err)
	}
	rec, _ = queue.GetRecord(ctx, "app1", "evt1")
	if rec.Status != notify.DeliveryStatusSent || rec.MessageID == nil || *rec.MessageID != "55555" {
		t.Fatalf("expected sent with message_id 55555, got %+v", rec)
	}

	// Fingerprint mismatch protection: enqueue evt2, fail once so snapshot is saved,
	// then swap notifier with changed webhook token -> ProcessPending marks dead with notification_target_changed
	mode.Store(0)
	_, _ = queue.Enqueue(ctx, "app1", "evt2", "email.sent", "guard me", nil)
	_, _ = queue.ProcessPending(ctx)

	changedNotifier, _ := notify.NewNotifier(notify.ENotificationConfig{
		Targets:    map[string]string{"ops": srv.URL + "/api/webhooks/100/tok_DIFFERENT"},
		Appearance: notify.ENotificationAppearance{Username: notify.StringPtr("Ops")},
	}, notify.ENotifierOptions{
		HTTPClient:               srv.Client(),
		AllowInsecureHTTPForTest: true,
	})
	queue2, _ := notify.NewGORMDeliveryQueue(notify.EGORMDeliveryQueueOptions{
		DB:       db,
		Source:   "resend",
		Notifier: changedNotifier,
		Clock:    clock,
	})
	now = now.Add(60 * time.Second)
	_, _ = queue2.ProcessPending(ctx)
	rec2, _ := queue2.GetRecord(ctx, "app1", "evt2")
	if rec2.Status != notify.DeliveryStatusDead || rec2.ErrorCode == nil || *rec2.ErrorCode != "notification_target_changed" {
		t.Fatalf("expected dead/notification_target_changed, got %+v", rec2)
	}
}

func TestResendWebhookVerificationAndRouting(t *testing.T) {
	gin.SetMode(gin.TestMode)
	secretRaw := []byte("0123456789abcdef0123456789abcdef")
	secret := "whsec_" + base64.StdEncoding.EncodeToString(secretRaw)
	fixedNow := time.Unix(1_700_000_000, 0)

	var received []notify.ENotificationEvent
	var failSink atomic.Bool

	router := gin.New()
	err := notify.RegisterResendWebhook(router, notify.EResendWebhookConfig{
		Secret: secret,
		Events: []string{"email.delivered"},
		Clock:  func() time.Time { return fixedNow },
	}, func(_ context.Context, ev notify.ENotificationEvent) (bool, error) {
		if failSink.Load() {
			return false, errors.New("downstream down")
		}
		received = append(received, ev)
		return true, nil
	})
	if err != nil {
		t.Fatalf("register resend webhook: %v", err)
	}

	signSvix := func(id string, ts int64, body []byte) string {
		mac := hmac.New(sha256.New, secretRaw)
		mac.Write([]byte(id + "." + strconv.FormatInt(ts, 10) + "."))
		mac.Write(body)
		return "v1," + base64.StdEncoding.EncodeToString(mac.Sum(nil))
	}

	// 1. Valid signed event
	body := []byte(`{"type":"email.delivered","data":{"email_id":"em_001"}}`)
	req := httptest.NewRequest(http.MethodPost, "/webhooks/resend", bytes.NewReader(body))
	req.Header.Set("svix-id", "msg_1")
	req.Header.Set("svix-timestamp", strconv.FormatInt(fixedNow.Unix(), 10))
	req.Header.Set("svix-signature", signSvix("msg_1", fixedNow.Unix(), body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusOK || len(received) != 1 || received[0].EventID != "msg_1" {
		t.Fatalf("expected 200 and 1 event, got %d %+v", w.Code, received)
	}

	// 2. Expired timestamp -> 401
	oldTS := fixedNow.Unix() - 600
	req = httptest.NewRequest(http.MethodPost, "/webhooks/resend", bytes.NewReader(body))
	req.Header.Set("svix-id", "msg_old")
	req.Header.Set("svix-timestamp", strconv.FormatInt(oldTS, 10))
	req.Header.Set("svix-signature", signSvix("msg_old", oldTS, body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for expired timestamp, got %d", w.Code)
	}

	// 3. Payload > 64KiB -> 413
	huge := bytes.Repeat([]byte("a"), 65*1024)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/resend", bytes.NewReader(huge))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413, got %d", w.Code)
	}

	// 4. Filtered event -> 200 ignored
	otherBody := []byte(`{"type":"email.opened","data":{"email_id":"em_002"}}`)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/resend", bytes.NewReader(otherBody))
	req.Header.Set("svix-id", "msg_2")
	req.Header.Set("svix-timestamp", strconv.FormatInt(fixedNow.Unix(), 10))
	req.Header.Set("svix-signature", signSvix("msg_2", fixedNow.Unix(), otherBody))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusOK || !strings.Contains(w.Body.String(), `"ignored":true`) {
		t.Fatalf("expected 200 ignored, got %d %s", w.Code, w.Body.String())
	}

	// 5. Sink error -> 502
	failSink.Store(true)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/resend", bytes.NewReader(body))
	req.Header.Set("svix-id", "msg_3")
	req.Header.Set("svix-timestamp", strconv.FormatInt(fixedNow.Unix(), 10))
	req.Header.Set("svix-signature", signSvix("msg_3", fixedNow.Unix(), body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusBadGateway {
		t.Fatalf("expected 502 on sink error, got %d", w.Code)
	}
}

func TestWechatPayWebhookVerificationAndRouting(t *testing.T) {
	gin.SetMode(gin.TestMode)
	var decrypted map[string]any
	var failSink atomic.Bool
	var captured []notify.ENotificationEvent

	verifier, err := notify.NewWechatPayNotificationVerifier(notify.EWechatPayNotifyConfig{
		MchID: "1900000109",
		AppID: "wx1234567890",
		Scope: "merchant_a",
	}, func(_ context.Context, _ map[string]string, _ []byte) (map[string]any, error) {
		return decrypted, nil
	})
	if err != nil {
		t.Fatalf("new verifier: %v", err)
	}

	router := gin.New()
	if err := notify.RegisterWechatPayWebhook(router, verifier, func(_ context.Context, ev notify.ENotificationEvent) (bool, error) {
		if failSink.Load() {
			return false, errors.New("db down")
		}
		captured = append(captured, ev)
		return true, nil
	}); err != nil {
		t.Fatalf("register wechatpay webhook: %v", err)
	}

	setWechatHeaders := func(req *http.Request, sig string) {
		req.Header.Set("Wechatpay-Signature", sig)
		req.Header.Set("Wechatpay-Timestamp", "1700000000")
		req.Header.Set("Wechatpay-Nonce", "nonce_abc123")
		req.Header.Set("Wechatpay-Serial", "SERIAL123456")
	}

	// 1. Payment success -> 204 & dedupe key wechat:payment:{order_no}:success
	decrypted = map[string]any{
		"id":          "ev_pay_1",
		"event_type":  "TRANSACTION.SUCCESS",
		"create_time": "2026-01-01T12:00:00+08:00",
		"resource": map[string]any{
			"mchid":          "1900000109",
			"appid":          "wx1234567890",
			"out_trade_no":   "ORD_2026_01",
			"transaction_id": "420000112233",
			"trade_type":     "JSAPI",
			"trade_state":    "SUCCESS",
			"amount": map[string]any{
				"total":    float64(1990),
				"currency": "CNY",
			},
		},
	}
	req := httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
	setWechatHeaders(req, "valid_sig")
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusNoContent || len(captured) != 1 || captured[0].EventID != "wechat:payment:ORD_2026_01:success" {
		t.Fatalf("expected 204 and payment event, got %d %+v", w.Code, captured)
	}

	// 1b. Missing any required Wechatpay header -> 401
	for _, missing := range []string{"Wechatpay-Signature", "Wechatpay-Timestamp", "Wechatpay-Nonce", "Wechatpay-Serial"} {
		req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
		setWechatHeaders(req, "valid_sig")
		req.Header.Del(missing)
		w = httptest.NewRecorder()
		router.ServeHTTP(w, req)
		if w.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401 when missing header %s, got %d", missing, w.Code)
		}
	}

	// 2. Reject WECHATPAY/SIGNTEST/ probe -> 401
	req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
	setWechatHeaders(req, "WECHATPAY/SIGNTEST/probe")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for SIGNTEST probe, got %d", w.Code)
	}

	// 3. Refund with refund_fen > amount_fen -> 401
	decrypted = map[string]any{
		"id":         "ev_ref_bad",
		"event_type": "REFUND.SUCCESS",
		"resource": map[string]any{
			"mchid":          "1900000109",
			"out_trade_no":   "ORD_2026_01",
			"transaction_id": "420000112233",
			"out_refund_no":  "REF_01",
			"refund_id":      "500001",
			"refund_status":  "SUCCESS",
			"amount": map[string]any{
				"total":  float64(1000),
				"refund": float64(1500),
			},
		},
	}
	req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
	setWechatHeaders(req, "valid_sig")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 when refund_fen > amount_fen, got %d", w.Code)
	}

	// 4. Valid refund -> 204 & dedupe key wechat:refund:{refund_no}:{refund_status}
	decrypted["resource"].(map[string]any)["amount"].(map[string]any)["refund"] = float64(500)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
	setWechatHeaders(req, "valid_sig")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusNoContent || len(captured) != 2 || captured[1].EventID != "wechat:refund:REF_01:SUCCESS" {
		t.Fatalf("expected 204 and refund event, got %d %+v", w.Code, captured)
	}

	// 5. Sink failure -> 503
	failSink.Store(true)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewBufferString(`{"raw":1}`))
	setWechatHeaders(req, "valid_sig")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 on sink error, got %d", w.Code)
	}

	// 6. Body > 64KiB -> 413
	req = httptest.NewRequest(http.MethodPost, "/webhooks/wechatpay", bytes.NewReader(bytes.Repeat([]byte("x"), 65*1024)))
	setWechatHeaders(req, "valid_sig")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413, got %d", w.Code)
	}
}

type testCertChain struct {
	rootKey  *ecdsa.PrivateKey
	rootCert *x509.Certificate
	rootDER  []byte
	interDER []byte
	leafDER  []byte
	x5c      []string
	leafKey  *ecdsa.PrivateKey
	now      time.Time
}

type appleCertChainOpts struct {
	omitLeafOID  bool
	omitInterOID bool
	leafIsCA     bool
	rootKey      *ecdsa.PrivateKey
	rootCert     *x509.Certificate
	rootDER      []byte
	now          time.Time
}

func generateTestAppleCertChain(t *testing.T) testCertChain {
	t.Helper()
	return generateTestAppleCertChainWithOpts(t, appleCertChainOpts{})
}

func generateTestAppleCertChainWithOpts(t *testing.T, opts appleCertChainOpts) testCertChain {
	t.Helper()
	now := opts.now
	if now.IsZero() {
		now = time.Now().UTC().Truncate(time.Second)
	}

	rootKey := opts.rootKey
	rootCert := opts.rootCert
	rootDER := opts.rootDER
	if rootKey == nil || rootCert == nil || len(rootDER) == 0 {
		var err error
		rootKey, err = ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
		if err != nil {
			t.Fatalf("gen root key: %v", err)
		}
		rootTmpl := &x509.Certificate{
			SerialNumber:          big.NewInt(1),
			Subject:               pkix.Name{CommonName: "Test Apple Root CA"},
			NotBefore:             now.Add(-time.Hour),
			NotAfter:              now.Add(24 * time.Hour),
			KeyUsage:              x509.KeyUsageCertSign | x509.KeyUsageCRLSign,
			BasicConstraintsValid: true,
			IsCA:                  true,
		}
		rootDER, err = x509.CreateCertificate(rand.Reader, rootTmpl, rootTmpl, &rootKey.PublicKey, rootKey)
		if err != nil {
			t.Fatalf("create root cert: %v", err)
		}
		rootCert, _ = x509.ParseCertificate(rootDER)
	}

	interKey, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	interTmpl := &x509.Certificate{
		SerialNumber:          big.NewInt(2),
		Subject:               pkix.Name{CommonName: "Test Apple Intermediate CA"},
		NotBefore:             now.Add(-time.Hour),
		NotAfter:              now.Add(24 * time.Hour),
		KeyUsage:              x509.KeyUsageCertSign | x509.KeyUsageCRLSign,
		BasicConstraintsValid: true,
		IsCA:                  true,
	}
	if !opts.omitInterOID {
		interTmpl.ExtraExtensions = []pkix.Extension{
			{Id: asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 2, 1}, Value: []byte{0x05, 0x00}},
		}
	}
	interDER, err := x509.CreateCertificate(rand.Reader, interTmpl, rootCert, &interKey.PublicKey, rootKey)
	if err != nil {
		t.Fatalf("create intermediate cert: %v", err)
	}
	interCert, _ := x509.ParseCertificate(interDER)

	leafKey, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	leafTmpl := &x509.Certificate{
		SerialNumber:          big.NewInt(3),
		Subject:               pkix.Name{CommonName: "Test Apple Leaf"},
		NotBefore:             now.Add(-time.Hour),
		NotAfter:              now.Add(24 * time.Hour),
		KeyUsage:              x509.KeyUsageDigitalSignature,
		ExtKeyUsage:           []x509.ExtKeyUsage{x509.ExtKeyUsageAny},
		BasicConstraintsValid: true,
		IsCA:                  opts.leafIsCA,
	}
	if !opts.omitLeafOID {
		leafTmpl.ExtraExtensions = []pkix.Extension{
			{Id: asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 11, 1}, Value: []byte{0x05, 0x00}},
		}
	}
	leafDER, err := x509.CreateCertificate(rand.Reader, leafTmpl, interCert, &leafKey.PublicKey, interKey)
	if err != nil {
		t.Fatalf("create leaf cert: %v", err)
	}

	return testCertChain{
		rootKey:  rootKey,
		rootCert: rootCert,
		rootDER:  rootDER,
		interDER: interDER,
		leafDER:  leafDER,
		x5c: []string{
			base64.StdEncoding.EncodeToString(leafDER),
			base64.StdEncoding.EncodeToString(interDER),
			base64.StdEncoding.EncodeToString(rootDER),
		},
		leafKey: leafKey,
		now:     now,
	}
}

func signAppleJWS(t *testing.T, chain testCertChain, claims jwt.MapClaims) string {
	t.Helper()
	tok := jwt.NewWithClaims(jwt.SigningMethodES256, claims)
	tok.Header["x5c"] = chain.x5c
	signed, err := tok.SignedString(chain.leafKey)
	if err != nil {
		t.Fatalf("sign apple jws: %v", err)
	}
	return signed
}

func TestAppleASCAndV2Webhooks(t *testing.T) {
	gin.SetMode(gin.TestMode)
	chain := generateTestAppleCertChain(t)
	untrustedChain := generateTestAppleCertChain(t)
	appAppleID := int64(6449999999)
	ascSecret := "super-secret-asc-webhook-hmac-key-32bytes"

	var ascEvents []notify.ENotificationEvent
	var v2Events []notify.ENotificationEvent

	router := gin.New()
	err := notify.RegisterAppleWebhooks(router, notify.EAppleWebhooksConfig{
		AppStoreConnect: &notify.EASCWebhookConfig{
			Apps: map[string]notify.EASCAppConfig{
				"6449999999": {Name: "DemoApp", Secret: ascSecret},
			},
		},
		AppleNotifications: &notify.EAppleNotificationsConfig{
			Apps: map[string]notify.EAppleNotificationAppConfig{
				"demo": {
					Name:             "DemoApp",
					BundleID:         "com.example.demo",
					Environment:      "Production",
					AppAppleID:       &appAppleID,
					RootCertificates: [][]byte{chain.rootDER},
					VerifyTime:       func() time.Time { return chain.now },
				},
			},
		},
	}, notify.EAppleWebhooksSinks{
		AppStoreConnect: func(_ context.Context, ev notify.ENotificationEvent) (bool, error) {
			ascEvents = append(ascEvents, ev)
			return true, nil
		},
		AppleNotifications: func(_ context.Context, ev notify.ENotificationEvent) (bool, error) {
			v2Events = append(v2Events, ev)
			return true, nil
		},
	})
	if err != nil {
		t.Fatalf("register apple webhooks: %v", err)
	}

	// --- ASC Webhook tests ---
	ascBody := []byte(`{
		"data": {
			"type": "appStoreVersionAppVersionStateUpdated",
			"id": "asc_evt_1",
			"version": 1,
			"attributes": {"newValue": "READY_FOR_SALE", "oldValue": "IN_REVIEW"},
			"relationships": {"instance": {"data": {"type": "appStoreVersions", "id": "ver_123"}}}
		}
	}`)
	mac := hmac.New(sha256.New, []byte(ascSecret))
	mac.Write(ascBody)
	validSig := "hmacsha256=" + hex.EncodeToString(mac.Sum(nil))

	req := httptest.NewRequest(http.MethodPost, "/webhooks/app-store-connect/6449999999", bytes.NewReader(ascBody))
	req.Header.Set("x-apple-signature", validSig)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusOK || len(ascEvents) != 1 || ascEvents[0].EventID != "asc_evt_1" {
		t.Fatalf("expected 200 and asc event, got %d %s", w.Code, w.Body.String())
	}

	// Invalid ASC signature -> 401
	req = httptest.NewRequest(http.MethodPost, "/webhooks/app-store-connect/6449999999", bytes.NewReader(ascBody))
	req.Header.Set("x-apple-signature", "hmacsha256=deadbeef")
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 on bad asc signature, got %d", w.Code)
	}

	// --- Apple Server Notifications V2 tests ---
	signedTx := signAppleJWS(t, chain, jwt.MapClaims{
		"bundleId":              "com.example.demo",
		"environment":           "Production",
		"productId":             "pro_monthly",
		"transactionId":         "tx_1001",
		"originalTransactionId": "orig_1001",
	})
	signedRenewal := signAppleJWS(t, chain, jwt.MapClaims{
		"originalTransactionId": "orig_1001",
		"autoRenewStatus":       1,
	})
	outerSigned := signAppleJWS(t, chain, jwt.MapClaims{
		"notificationUUID": "uuid-v2-001",
		"notificationType": "SUBSCRIBED",
		"subtype":          "INITIAL_BUY",
		"signedDate":       chain.now.UnixMilli(),
		"data": map[string]any{
			"bundleId":              "com.example.demo",
			"environment":           "Production",
			"appAppleId":            appAppleID,
			"signedTransactionInfo": signedTx,
			"signedRenewalInfo":     signedRenewal,
		},
	})

	v2Body, _ := json.Marshal(map[string]string{"signedPayload": outerSigned})
	req = httptest.NewRequest(http.MethodPost, "/webhooks/foundations/apple/demo", bytes.NewReader(v2Body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusOK || len(v2Events) != 1 {
		t.Fatalf("expected 200 and v2 event, got %d %s", w.Code, w.Body.String())
	}
	if v2Events[0].EventID != "uuid-v2-001" || v2Events[0].Data["product_id"] != "pro_monthly" {
		t.Fatalf("unexpected v2 event: %+v", v2Events[0])
	}

	// Untrusted root certificate -> 401
	untrustedOuter := signAppleJWS(t, untrustedChain, jwt.MapClaims{
		"notificationUUID": "uuid-bad",
		"notificationType": "SUBSCRIBED",
		"data": map[string]any{
			"bundleId":    "com.example.demo",
			"environment": "Production",
			"appAppleId":  appAppleID,
		},
	})
	badBody, _ := json.Marshal(map[string]string{"signedPayload": untrustedOuter})
	req = httptest.NewRequest(http.MethodPost, "/webhooks/foundations/apple/demo", bytes.NewReader(badBody))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for untrusted x5c chain, got %d", w.Code)
	}

	// BundleID mismatch -> 401
	wrongBundle := signAppleJWS(t, chain, jwt.MapClaims{
		"notificationUUID": "uuid-wrong-bundle",
		"notificationType": "SUBSCRIBED",
		"data": map[string]any{
			"bundleId":    "com.example.other",
			"environment": "Production",
			"appAppleId":  appAppleID,
		},
	})
	wrongBody, _ := json.Marshal(map[string]string{"signedPayload": wrongBundle})
	req = httptest.NewRequest(http.MethodPost, "/webhooks/foundations/apple/demo", bytes.NewReader(wrongBody))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for bundleId mismatch, got %d", w.Code)
	}

	// Payload > 256KiB -> 413
	hugeV2 := bytes.Repeat([]byte("a"), 257*1024)
	req = httptest.NewRequest(http.MethodPost, "/webhooks/foundations/apple/demo", bytes.NewReader(hugeV2))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	if w.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413 for >256KiB Apple V2 body, got %d", w.Code)
	}

	// Negative x5c hardening tests (sharing the same trusted root).
	postSigned := func(signed string) int {
		b, _ := json.Marshal(map[string]string{"signedPayload": signed})
		r := httptest.NewRequest(http.MethodPost, "/webhooks/foundations/apple/demo", bytes.NewReader(b))
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, r)
		return rec.Code
	}
	validClaims := func(id string) jwt.MapClaims {
		return jwt.MapClaims{
			"notificationUUID": id,
			"notificationType": "SUBSCRIBED",
			"data": map[string]any{
				"bundleId":    "com.example.demo",
				"environment": "Production",
				"appAppleId":  appAppleID,
			},
		}
	}

	// 1. Missing leaf OID -> 401
	noLeafOID := generateTestAppleCertChainWithOpts(t, appleCertChainOpts{
		rootKey: chain.rootKey, rootCert: chain.rootCert, rootDER: chain.rootDER, now: chain.now, omitLeafOID: true,
	})
	if code := postSigned(signAppleJWS(t, noLeafOID, validClaims("uuid-no-leaf-oid"))); code != http.StatusUnauthorized {
		t.Fatalf("expected 401 when leaf OID missing, got %d", code)
	}

	// 2. Missing intermediate OID -> 401
	noInterOID := generateTestAppleCertChainWithOpts(t, appleCertChainOpts{
		rootKey: chain.rootKey, rootCert: chain.rootCert, rootDER: chain.rootDER, now: chain.now, omitInterOID: true,
	})
	if code := postSigned(signAppleJWS(t, noInterOID, validClaims("uuid-no-inter-oid"))); code != http.StatusUnauthorized {
		t.Fatalf("expected 401 when intermediate OID missing, got %d", code)
	}

	// 3. Leaf certificate marked IsCA -> 401
	leafCA := generateTestAppleCertChainWithOpts(t, appleCertChainOpts{
		rootKey: chain.rootKey, rootCert: chain.rootCert, rootDER: chain.rootDER, now: chain.now, leafIsCA: true,
	})
	if code := postSigned(signAppleJWS(t, leafCA, validClaims("uuid-leaf-ca"))); code != http.StatusUnauthorized {
		t.Fatalf("expected 401 when leaf cert is CA, got %d", code)
	}

	// 4. Chain length > 4 -> 401
	longChain := chain
	longChain.x5c = append(append([]string{}, chain.x5c...), chain.x5c[1], chain.x5c[2])
	if code := postSigned(signAppleJWS(t, longChain, validClaims("uuid-long-chain"))); code != http.StatusUnauthorized {
		t.Fatalf("expected 401 when x5c length > 4, got %d", code)
	}

	// 5. Non-ES256 algorithm (RS256) signed with trusted root -> 401
	rsaKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("gen rsa key: %v", err)
	}
	interCert, _ := x509.ParseCertificate(chain.interDER)
	// Create an intermediate signed by trusted root, then an RSA leaf signed by that intermediate.
	interKey2, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	interTmpl2 := &x509.Certificate{
		SerialNumber:          big.NewInt(20),
		Subject:               pkix.Name{CommonName: "Test Apple Inter 2"},
		NotBefore:             chain.now.Add(-time.Hour),
		NotAfter:              chain.now.Add(24 * time.Hour),
		KeyUsage:              x509.KeyUsageCertSign | x509.KeyUsageCRLSign,
		BasicConstraintsValid: true,
		IsCA:                  true,
		ExtraExtensions: []pkix.Extension{
			{Id: asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 2, 1}, Value: []byte{0x05, 0x00}},
		},
	}
	interDER2, err := x509.CreateCertificate(rand.Reader, interTmpl2, chain.rootCert, &interKey2.PublicKey, chain.rootKey)
	if err != nil {
		t.Fatalf("create inter2: %v", err)
	}
	interCert2, _ := x509.ParseCertificate(interDER2)
	_ = interCert
	rsaLeafTmpl := &x509.Certificate{
		SerialNumber:          big.NewInt(21),
		Subject:               pkix.Name{CommonName: "Test RSA Leaf"},
		NotBefore:             chain.now.Add(-time.Hour),
		NotAfter:              chain.now.Add(24 * time.Hour),
		KeyUsage:              x509.KeyUsageDigitalSignature,
		ExtKeyUsage:           []x509.ExtKeyUsage{x509.ExtKeyUsageAny},
		BasicConstraintsValid: true,
		ExtraExtensions: []pkix.Extension{
			{Id: asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 11, 1}, Value: []byte{0x05, 0x00}},
		},
	}
	rsaLeafDER, err := x509.CreateCertificate(rand.Reader, rsaLeafTmpl, interCert2, &rsaKey.PublicKey, interKey2)
	if err != nil {
		t.Fatalf("create rsa leaf: %v", err)
	}
	rsaTok := jwt.NewWithClaims(jwt.SigningMethodRS256, validClaims("uuid-rs256"))
	rsaTok.Header["x5c"] = []string{
		base64.StdEncoding.EncodeToString(rsaLeafDER),
		base64.StdEncoding.EncodeToString(interDER2),
		base64.StdEncoding.EncodeToString(chain.rootDER),
	}
	rsaSigned, err := rsaTok.SignedString(rsaKey)
	if err != nil {
		t.Fatalf("sign rs256: %v", err)
	}
	if code := postSigned(rsaSigned); code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for non-ES256 algorithm, got %d", code)
	}
}
