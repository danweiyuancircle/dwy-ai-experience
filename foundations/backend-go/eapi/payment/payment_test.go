package payment

import (
	"context"
	"crypto"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

func newPaymentTestDB(t *testing.T, useGoose bool) *gorm.DB {
	t.Helper()
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{
		Logger: logger.Default.LogMode(logger.Silent),
	})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("db.DB(): %v", err)
	}
	sqlDB.SetMaxOpenConns(1)
	t.Cleanup(func() { _ = sqlDB.Close() })

	if useGoose {
		if err := Migrate(context.Background(), sqlDB, "sqlite"); err != nil {
			t.Fatalf("goose Migrate: %v", err)
		}
	} else {
		if err := AutoMigrate(db); err != nil {
			t.Fatalf("AutoMigrate: %v", err)
		}
	}
	return db
}

type mockGateway struct {
	channel      string
	mu           sync.Mutex
	createCalls  int
	closeCalls   int
	queryResult  *EOrderQueryResult
	notifyResult *EPaymentNotifyResult
	refundResult *ECreateRefundResult
	refundErr    error
	refundNotify *ERefundNotifyResult
}

func (m *mockGateway) Channel() string { return m.channel }

func (m *mockGateway) CreateNativeOrder(_ context.Context, req ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error) {
	m.mu.Lock()
	m.createCalls++
	m.mu.Unlock()
	return &ECreateNativeOrderResult{
		CodeURL: "weixin://wxpay/bizpayurl?pr=" + req.OrderNo,
	}, nil
}

func (m *mockGateway) QueryOrder(_ context.Context, orderNo string) (*EOrderQueryResult, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.queryResult != nil {
		cp := *m.queryResult
		if cp.OrderNo == "" {
			cp.OrderNo = orderNo
		}
		return &cp, nil
	}
	return &EOrderQueryResult{OrderNo: orderNo, Status: OrderStatusPending}, nil
}

func (m *mockGateway) VerifyNotify(_ context.Context, _ http.Header, _ []byte) (*EPaymentNotifyResult, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.notifyResult == nil {
		return nil, newVerifyFailedError("bad signature", nil)
	}
	cp := *m.notifyResult
	return &cp, nil
}

func (m *mockGateway) CreateRefund(_ context.Context, req ECreateRefundRequest) (*ECreateRefundResult, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.refundErr != nil {
		return nil, m.refundErr
	}
	if m.refundResult != nil {
		cp := *m.refundResult
		if cp.RefundNo == "" {
			cp.RefundNo = req.RefundNo
		}
		return &cp, nil
	}
	return &ECreateRefundResult{
		RefundNo:        req.RefundNo,
		ChannelRefundNo: "CH-RFD-" + req.RefundNo,
		Status:          RefundStatusPending,
	}, nil
}

func (m *mockGateway) VerifyRefundNotify(_ context.Context, _ http.Header, _ []byte) (*ERefundNotifyResult, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.refundNotify == nil {
		return nil, newVerifyFailedError("bad refund signature", nil)
	}
	cp := *m.refundNotify
	return &cp, nil
}

func (m *mockGateway) CloseOrder(_ context.Context, _ string) error {
	m.mu.Lock()
	m.closeCalls++
	m.mu.Unlock()
	return nil
}

func assertPaymentCode(t *testing.T, err error, wantCode string) {
	t.Helper()
	if err == nil {
		t.Fatalf("expected error code %q, got nil", wantCode)
	}
	ee, ok := eapierrors.As(err)
	if !ok {
		t.Fatalf("expected *EError with code %q, got %T: %v", wantCode, err, err)
	}
	if ee.Code != wantCode {
		t.Fatalf("error code = %q, want %q (msg=%q)", ee.Code, wantCode, ee.Message)
	}
}

func TestPaymentMigrations_GooseAndAutoMigrate(t *testing.T) {
	dbGoose := newPaymentTestDB(t, true)
	sqlDB, _ := dbGoose.DB()
	if err := Migrate(context.Background(), sqlDB, "sqlite"); err != nil {
		t.Fatalf("second Migrate must be idempotent: %v", err)
	}

	dbAuto := newPaymentTestDB(t, false)
	for _, m := range AllModels() {
		if !dbAuto.Migrator().HasTable(m) {
			t.Fatalf("AutoMigrate missing table %T", m)
		}
	}
}

func TestUnconfiguredGateway_FailClosed(t *testing.T) {
	db := newPaymentTestDB(t, true)
	svc, err := NewPaymentService(db, EPaymentConfig{}, nil)
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	_, err = svc.CreatePayment(context.Background(), ECreatePaymentInput{
		UserID:         "u-1",
		IdempotencyKey: "idem-unconf-1",
		AmountFen:      100,
		Channel:        ChannelWechatPay,
		Description:    "Test",
	})
	assertPaymentCode(t, err, CodePaymentNotConfigured)
	if !errors.Is(err, ErrPaymentNotConfigured) {
		t.Fatalf("expected errors.Is(err, ErrPaymentNotConfigured)")
	}
}

func TestPaymentService_IdempotencyNotifyAmountSyncCloseAndRefunds(t *testing.T) {
	db := newPaymentTestDB(t, true)
	var paidHookCalls atomic.Int32
	svc, err := NewPaymentService(db, EPaymentConfig{OrderTTL: 15 * time.Minute}, func(_ context.Context, _ *gorm.DB, _ *EPaymentOrder) error {
		paidHookCalls.Add(1)
		return nil
	})
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	gw := &mockGateway{channel: ChannelWechatPay}
	svc.RegisterGateway(gw)

	ctx := context.Background()

	// 金额越界校验。
	_, err = svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID: "u-1", IdempotencyKey: "bad-amt", AmountFen: 0, Channel: ChannelWechatPay, Description: "bad",
	})
	assertPaymentCode(t, err, CodePaymentInvalidAmount)
	_, err = svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID: "u-1", IdempotencyKey: "bad-amt-2", AmountFen: MaxAmountFen + 1, Channel: ChannelWechatPay, Description: "bad",
	})
	assertPaymentCode(t, err, CodePaymentInvalidAmount)

	// 幂等创建与并发安全。
	order1, err := svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID:         "u-1",
		IdempotencyKey: "idem-order-1",
		AmountFen:      1000,
		Channel:        ChannelWechatPay,
		Description:    "Pro Monthly",
	})
	if err != nil {
		t.Fatalf("CreatePayment: %v", err)
	}
	order1Dup, err := svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID:         "u-1",
		IdempotencyKey: "idem-order-1",
		AmountFen:      1000,
		Channel:        ChannelWechatPay,
		Description:    "Pro Monthly",
	})
	if err != nil || order1Dup.OrderNo != order1.OrderNo || gw.createCalls != 1 {
		t.Fatalf("idempotency reuse failed: orderNo=%s dup=%s calls=%d err=%v", order1.OrderNo, order1Dup.OrderNo, gw.createCalls, err)
	}

	// 未支付订单不可退款。
	_, err = svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: order1.OrderNo, AmountFen: 100})
	assertPaymentCode(t, err, CodePaymentInvalidState)

	// 回调金额被篡改必须拒绝（401 PAYMENT_VERIFY_FAILED）且不触发 hook。
	gw.notifyResult = &EPaymentNotifyResult{
		OrderNo:        order1.OrderNo,
		ChannelTradeNo: "WX-TX-001",
		Status:         OrderStatusSuccess,
		AmountFen:      999,
		RawBody:        `{"tampered":true}`,
	}
	_, err = svc.HandlePaymentNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	assertPaymentCode(t, err, CodePaymentVerifyFailed)
	if paidHookCalls.Load() != 0 {
		t.Fatalf("paidHook should not run on tampered amount")
	}

	// 正确金额回调：推进到 success 并触发 1 次 hook；重复重放幂等不重复触发。
	gw.notifyResult.AmountFen = 1000
	paidOrder, err := svc.HandlePaymentNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	if err != nil || paidOrder.Status != OrderStatusSuccess {
		t.Fatalf("HandlePaymentNotify: order=%+v err=%v", paidOrder, err)
	}
	if _, err := svc.HandlePaymentNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}")); err != nil {
		t.Fatalf("replay HandlePaymentNotify: %v", err)
	}
	if paidHookCalls.Load() != 1 {
		t.Fatalf("expected paidHook called exactly once, got %d", paidHookCalls.Load())
	}

	// 多次部分退款：400 + 600 = 1000，再退 1 分必须返回 PAYMENT_REFUND_EXCEEDED。
	r1, err := svc.CreateRefund(ctx, ECreateRefundInput{
		OrderNo:   order1.OrderNo,
		RefundNo:  "RFD-PART-1",
		AmountFen: 400,
		Reason:    "partial 1",
	})
	if err != nil || r1.Status != RefundStatusPending {
		t.Fatalf("CreateRefund 1: %+v err=%v", r1, err)
	}
	// 同 refund_no 幂等复用。
	r1Dup, err := svc.CreateRefund(ctx, ECreateRefundInput{
		OrderNo:   order1.OrderNo,
		RefundNo:  "RFD-PART-1",
		AmountFen: 400,
	})
	if err != nil || r1Dup.ID != r1.ID {
		t.Fatalf("refund idempotency failed: %+v err=%v", r1Dup, err)
	}

	// 收到退款成功回调 -> 退款单 success，订单进入 refund 状态。
	gw.refundNotify = &ERefundNotifyResult{
		OrderNo:         order1.OrderNo,
		RefundNo:        "RFD-PART-1",
		ChannelRefundNo: "WX-RFD-001",
		RefundAmountFen: 400,
		Status:          RefundStatusSuccess,
		RawBody:         `{"status":"SUCCESS"}`,
	}
	r1Done, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	if err != nil || r1Done.Status != RefundStatusSuccess {
		t.Fatalf("HandleRefundNotify success: %+v err=%v", r1Done, err)
	}

	// 发起第 2 笔 600 分退款，随后模拟退款失败回调，确认预占额度回滚。
	r2, err := svc.CreateRefund(ctx, ECreateRefundInput{
		OrderNo:   order1.OrderNo,
		RefundNo:  "RFD-PART-2",
		AmountFen: 600,
	})
	if err != nil || r2.Status != RefundStatusPending {
		t.Fatalf("CreateRefund 2: %+v err=%v", r2, err)
	}
	// 此时已占满 1000，再退 1 分应被拒绝。
	_, err = svc.CreateRefund(ctx, ECreateRefundInput{
		OrderNo:   order1.OrderNo,
		RefundNo:  "RFD-OVERFLOW",
		AmountFen: 1,
	})
	assertPaymentCode(t, err, CodePaymentRefundExceed)

	// 模拟第 2 笔退款失败回调，额度回滚回 400，之后可重新发起 600 分退款。
	gw.refundNotify = &ERefundNotifyResult{
		OrderNo:         order1.OrderNo,
		RefundNo:        "RFD-PART-2",
		ChannelRefundNo: "WX-RFD-002",
		RefundAmountFen: 600,
		Status:          RefundStatusFailed,
		RawBody:         `{"status":"ABNORMAL"}`,
	}
	r2Failed, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	if err != nil || r2Failed.Status != RefundStatusFailed {
		t.Fatalf("HandleRefundNotify failed: %+v err=%v", r2Failed, err)
	}
	ordAfterRollback, _ := svc.GetOrder(ctx, order1.OrderNo)
	if ordAfterRollback.RefundedFen != 400 {
		t.Fatalf("expected refunded_fen rolled back to 400, got %d", ordAfterRollback.RefundedFen)
	}
	if _, err := svc.CreateRefund(ctx, ECreateRefundInput{
		OrderNo:   order1.OrderNo,
		RefundNo:  "RFD-PART-3",
		AmountFen: 600,
	}); err != nil {
		t.Fatalf("CreateRefund after rollback should succeed: %v", err)
	}

	// 测试 SyncOrderStatus 主动对账 + CloseOrder 关单。
	order2, err := svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID: "u-2", IdempotencyKey: "idem-order-2", AmountFen: 250, Channel: ChannelWechatPay, Description: "Sync Test",
	})
	if err != nil {
		t.Fatalf("CreatePayment order2: %v", err)
	}
	gw.queryResult = &EOrderQueryResult{
		OrderNo:        order2.OrderNo,
		ChannelTradeNo: "WX-TX-002",
		Status:         OrderStatusSuccess,
		AmountFen:      250,
	}
	synced, err := svc.SyncOrderStatus(ctx, order2.OrderNo)
	if err != nil || synced.Status != OrderStatusSuccess || paidHookCalls.Load() != 2 {
		t.Fatalf("SyncOrderStatus failed: order=%+v hooks=%d err=%v", synced, paidHookCalls.Load(), err)
	}

	order3, err := svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID: "u-3", IdempotencyKey: "idem-order-3", AmountFen: 500, Channel: ChannelWechatPay, Description: "Close Test",
	})
	if err != nil {
		t.Fatalf("CreatePayment order3: %v", err)
	}
	closed, err := svc.CloseOrder(ctx, order3.OrderNo)
	if err != nil || closed.Status != OrderStatusClosed || gw.closeCalls != 1 {
		t.Fatalf("CloseOrder failed: order=%+v closeCalls=%d err=%v", closed, gw.closeCalls, err)
	}
}

func generateTestRSAKeys(t *testing.T) (*rsa.PrivateKey, string, string) {
	t.Helper()
	priv, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa.GenerateKey: %v", err)
	}
	privBytes, err := x509.MarshalPKCS8PrivateKey(priv)
	if err != nil {
		t.Fatalf("MarshalPKCS8PrivateKey: %v", err)
	}
	pubBytes, err := x509.MarshalPKIXPublicKey(&priv.PublicKey)
	if err != nil {
		t.Fatalf("MarshalPKIXPublicKey: %v", err)
	}
	privPEM := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: privBytes}))
	pubPEM := string(pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: pubBytes}))
	return priv, privPEM, pubPEM
}

func TestWechatPayGateway_ProtocolSignVerifyDecryptAndSignTestGuard(t *testing.T) {
	mchPriv, mchPrivPEM, _ := generateTestRSAKeys(t)
	wxPriv, _, wxPubPEM := generateTestRSAKeys(t)
	_ = mchPriv
	apiV3Key := "0123456789abcdef0123456789abcdef" // 32 bytes

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") == "" {
			http.Error(w, "missing auth", http.StatusUnauthorized)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/v3/pay/transactions/native":
			_ = json.NewEncoder(w).Encode(map[string]string{"code_url": "weixin://wxpay/test-qr"})
		default:
			w.WriteHeader(http.StatusNoContent)
		}
	}))
	defer srv.Close()

	gw, err := NewWechatPayGateway(EWechatPayConfig{
		AppID:           "wx-app-1",
		MchID:           "1900000001",
		CertSerialNo:    "MCH-SERIAL-1",
		APIV3Key:        apiV3Key,
		APIClientKeyPEM: mchPrivPEM,
		PublicKeyID:     "PUB_KEY_ID_TEST",
		PublicKeyPEM:    wxPubPEM,
		NotifyURL:       "https://api.example.com/pay/wechat/notify",
		BaseURL:         srv.URL,
		HTTPClient:      srv.Client(),
	})
	if err != nil {
		t.Fatalf("NewWechatPayGateway: %v", err)
	}

	ctx := context.Background()
	res, err := gw.CreateNativeOrder(ctx, ECreateNativeOrderRequest{
		OrderNo: "ORD-WX-1", AmountFen: 188, Description: "Coffee", ExpiresAt: time.Now().Add(10 * time.Minute),
	})
	if err != nil || res.CodeURL != "weixin://wxpay/test-qr" {
		t.Fatalf("CreateNativeOrder: %+v err=%v", res, err)
	}

	// 构造真实 AES-256-GCM 密文与微信 RSA 签名，验证 VerifyNotify 完整路径。
	plainPayload := `{"appid":"wx-app-1","mchid":"1900000001","out_trade_no":"ORD-WX-1","transaction_id":"4200001","trade_state":"SUCCESS","amount":{"total":188,"currency":"CNY"}}`
	block, _ := aes.NewCipher([]byte(apiV3Key))
	gcm, _ := cipher.NewGCM(block)
	gcmNonce := "123456789012"
	aad := "transaction"
	ct := gcm.Seal(nil, []byte(gcmNonce), []byte(plainPayload), []byte(aad))

	notifyBody, _ := json.Marshal(map[string]any{
		"resource": map[string]string{
			"algorithm":       "AEAD_AES_256_GCM",
			"ciphertext":      base64.StdEncoding.EncodeToString(ct),
			"associated_data": aad,
			"nonce":           gcmNonce,
		},
	})
	ts := strconv.FormatInt(time.Now().Unix(), 10)
	hdrNonce := "nonce-abc-123"
	msg := ts + "\n" + hdrNonce + "\n" + string(notifyBody) + "\n"
	digest := sha256.Sum256([]byte(msg))
	sigBytes, _ := rsa.SignPKCS1v15(rand.Reader, wxPriv, crypto.SHA256, digest[:])

	headers := http.Header{}
	headers.Set("Wechatpay-Serial", "PUB_KEY_ID_TEST")
	headers.Set("Wechatpay-Timestamp", ts)
	headers.Set("Wechatpay-Nonce", hdrNonce)
	headers.Set("Wechatpay-Signature", base64.StdEncoding.EncodeToString(sigBytes))

	parsed, err := gw.VerifyNotify(ctx, headers, notifyBody)
	if err != nil || parsed.OrderNo != "ORD-WX-1" || parsed.AmountFen != 188 || parsed.Status != OrderStatusSuccess {
		t.Fatalf("VerifyNotify valid failed: %+v err=%v", parsed, err)
	}

	// WECHATPAY/SIGNTEST/ 探针必须被拒绝。
	headers.Set("Wechatpay-Signature", "WECHATPAY/SIGNTEST/fake-probe")
	_, err = gw.VerifyNotify(ctx, headers, notifyBody)
	assertPaymentCode(t, err, CodePaymentVerifyFailed)
}

func TestAlipayGateway_ProtocolPrecreateAndNotifyVerification(t *testing.T) {
	_, appPrivPEM, _ := generateTestRSAKeys(t)
	aliPriv, _, aliPubPEM := generateTestRSAKeys(t)

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_ = r.ParseForm()
		method := r.Form.Get("method")
		w.Header().Set("Content-Type", "application/json")
		switch method {
		case "alipay.trade.precreate":
			node := `{"code":"10000","msg":"Success","out_trade_no":"ORD-ALI-1","qr_code":"https://qr.alipay.com/bax123"}`
			digest := sha256.Sum256([]byte(node))
			sig, _ := rsa.SignPKCS1v15(rand.Reader, aliPriv, crypto.SHA256, digest[:])
			_, _ = fmt.Fprintf(w, `{"alipay_trade_precreate_response":%s,"sign":%q}`, node, base64.StdEncoding.EncodeToString(sig))
		case "alipay.trade.refund":
			node := `{"code":"10000","msg":"Success","trade_no":"202612220001","fund_change":"Y"}`
			digest := sha256.Sum256([]byte(node))
			sig, _ := rsa.SignPKCS1v15(rand.Reader, aliPriv, crypto.SHA256, digest[:])
			_, _ = fmt.Fprintf(w, `{"alipay_trade_refund_response":%s,"sign":%q}`, node, base64.StdEncoding.EncodeToString(sig))
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	gw, err := NewAlipayGateway(EAlipayConfig{
		AppID:              "2021000000000001",
		PrivateKeyPEM:      appPrivPEM,
		AlipayPublicKeyPEM: aliPubPEM,
		NotifyURL:          "https://api.example.com/pay/alipay/notify",
		GatewayURL:         srv.URL,
		HTTPClient:         srv.Client(),
	})
	if err != nil {
		t.Fatalf("NewAlipayGateway: %v", err)
	}

	ctx := context.Background()
	res, err := gw.CreateNativeOrder(ctx, ECreateNativeOrderRequest{
		OrderNo: "ORD-ALI-1", AmountFen: 1234, Description: "Alipay Item",
	})
	if err != nil || res.CodeURL != "https://qr.alipay.com/bax123" {
		t.Fatalf("Alipay CreateNativeOrder: %+v err=%v", res, err)
	}

	rfd, err := gw.CreateRefund(ctx, ECreateRefundRequest{
		OrderNo: "ORD-ALI-1", RefundNo: "RFD-ALI-1", RefundAmountFen: 500, TotalAmountFen: 1234,
	})
	if err != nil || rfd.Status != RefundStatusSuccess {
		t.Fatalf("Alipay CreateRefund: %+v err=%v", rfd, err)
	}

	// 构造真实 RSA2 签名的支付宝异步通知表单并验签。
	form := url.Values{
		"app_id":       {"2021000000000001"},
		"out_trade_no": {"ORD-ALI-1"},
		"trade_no":     {"202612220001"},
		"trade_status": {"TRADE_SUCCESS"},
		"total_amount": {"12.34"},
		"gmt_payment":  {"2026-12-22 10:30:00"},
		"sign_type":    {"RSA2"},
	}
	content := buildAlipaySignContent(form, true)
	digest := sha256.Sum256([]byte(content))
	sig, _ := rsa.SignPKCS1v15(rand.Reader, aliPriv, crypto.SHA256, digest[:])
	form.Set("sign", base64.StdEncoding.EncodeToString(sig))

	parsed, err := gw.VerifyNotify(ctx, http.Header{}, []byte(form.Encode()))
	if err != nil || parsed.OrderNo != "ORD-ALI-1" || parsed.AmountFen != 1234 || parsed.Status != OrderStatusSuccess {
		t.Fatalf("Alipay VerifyNotify valid: %+v err=%v", parsed, err)
	}

	// 篡改金额后必须验签失败。
	form.Set("total_amount", "0.01")
	_, err = gw.VerifyNotify(ctx, http.Header{}, []byte(form.Encode()))
	assertPaymentCode(t, err, CodePaymentVerifyFailed)
}

func newFileSQLiteTestDB(t *testing.T, maxOpenConns int) *gorm.DB {
	t.Helper()
	dbPath := filepath.Join(t.TempDir(), "payment_concurrent.db")
	// _txlock=immediate 让 SQLite 多连接并发事务直接以 BEGIN IMMEDIATE 排队配合 busy_timeout，避免 DEFERRED 读转写时触发 SQLITE_BUSY_SNAPSHOT(517)。
	dsn := fmt.Sprintf("file:%s?_pragma=busy_timeout(5000)&_pragma=journal_mode(WAL)&_txlock=immediate", dbPath)
	db, err := gorm.Open(sqlite.Open(dsn), &gorm.Config{
		Logger: logger.Default.LogMode(logger.Silent),
	})
	if err != nil {
		t.Fatalf("open file sqlite: %v", err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("db.DB(): %v", err)
	}
	sqlDB.SetMaxOpenConns(maxOpenConns)
	t.Cleanup(func() { _ = sqlDB.Close() })

	if err := Migrate(context.Background(), sqlDB, "sqlite"); err != nil {
		t.Fatalf("goose Migrate file sqlite: %v", err)
	}
	return db
}

func signWechatTestNotify(t *testing.T, wxPriv *rsa.PrivateKey, apiV3Key, publicKeyID, plainPayload, aad, gcmNonce string) (http.Header, []byte) {
	t.Helper()
	block, err := aes.NewCipher([]byte(apiV3Key))
	if err != nil {
		t.Fatalf("aes.NewCipher: %v", err)
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		t.Fatalf("cipher.NewGCM: %v", err)
	}
	ct := gcm.Seal(nil, []byte(gcmNonce), []byte(plainPayload), []byte(aad))
	notifyBody, err := json.Marshal(map[string]any{
		"resource": map[string]string{
			"algorithm":       "AEAD_AES_256_GCM",
			"ciphertext":      base64.StdEncoding.EncodeToString(ct),
			"associated_data": aad,
			"nonce":           gcmNonce,
		},
	})
	if err != nil {
		t.Fatalf("json.Marshal: %v", err)
	}
	ts := strconv.FormatInt(time.Now().Unix(), 10)
	hdrNonce := "nonce-test-123"
	msg := ts + "\n" + hdrNonce + "\n" + string(notifyBody) + "\n"
	digest := sha256.Sum256([]byte(msg))
	sigBytes, err := rsa.SignPKCS1v15(rand.Reader, wxPriv, crypto.SHA256, digest[:])
	if err != nil {
		t.Fatalf("rsa.SignPKCS1v15: %v", err)
	}
	headers := http.Header{}
	headers.Set("Wechatpay-Serial", publicKeyID)
	headers.Set("Wechatpay-Timestamp", ts)
	headers.Set("Wechatpay-Nonce", hdrNonce)
	headers.Set("Wechatpay-Signature", base64.StdEncoding.EncodeToString(sigBytes))
	return headers, notifyBody
}

func seedPaidOrder(t *testing.T, svc *EPaymentService, gw *mockGateway, idemKey string, amountFen int64) *EPaymentOrder {
	t.Helper()
	ctx := context.Background()
	order, err := svc.CreatePayment(ctx, ECreatePaymentInput{
		UserID:         "u-seed",
		IdempotencyKey: idemKey,
		AmountFen:      amountFen,
		Channel:        gw.channel,
		Description:    "Seed Paid Order",
	})
	if err != nil {
		t.Fatalf("CreatePayment: %v", err)
	}
	gw.mu.Lock()
	gw.notifyResult = &EPaymentNotifyResult{
		OrderNo:        order.OrderNo,
		ChannelTradeNo: "TX-" + order.OrderNo,
		Status:         OrderStatusSuccess,
		AmountFen:      amountFen,
		RawBody:        `{"status":"SUCCESS"}`,
	}
	gw.mu.Unlock()
	paid, err := svc.HandlePaymentNotify(ctx, gw.channel, http.Header{}, []byte("{}"))
	if err != nil || paid.Status != OrderStatusSuccess {
		t.Fatalf("HandlePaymentNotify: order=%+v err=%v", paid, err)
	}
	return paid
}

// P0-1: 微信/支付宝退款遇到超时、408/429/5xx 保持 pending 与预占额度，由异步回调收敛；明确 400 或业务拒绝码立即回滚。
func TestRefundErrorClassification_UncertainKeepsPendingAndDefiniteRejectRollsBack(t *testing.T) {
	_, mchPrivPEM, _ := generateTestRSAKeys(t)
	wxPriv, _, wxPubPEM := generateTestRSAKeys(t)
	apiV3Key := "0123456789abcdef0123456789abcdef"

	var nextHTTPStatus atomic.Int32
	var sleepBeforeReply atomic.Bool
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		if r.URL.Path == "/v3/pay/transactions/native" {
			_ = json.NewEncoder(w).Encode(map[string]string{"code_url": "weixin://wxpay/refund-test"})
			return
		}
		if r.URL.Path == "/v3/refund/domestic/refunds" {
			if sleepBeforeReply.Load() {
				time.Sleep(150 * time.Millisecond)
				return
			}
			code := int(nextHTTPStatus.Load())
			w.WriteHeader(code)
			_, _ = fmt.Fprintf(w, `{"code":"ERR_%d","message":"simulated"}`, code)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	defer srv.Close()

	client := srv.Client()
	client.Timeout = 50 * time.Millisecond

	gw, err := NewWechatPayGateway(EWechatPayConfig{
		AppID:           "wx-app-rfd",
		MchID:           "1900000099",
		CertSerialNo:    "MCH-SERIAL-99",
		APIV3Key:        apiV3Key,
		APIClientKeyPEM: mchPrivPEM,
		PublicKeyID:     "PUB_KEY_ID_RFD",
		PublicKeyPEM:    wxPubPEM,
		NotifyURL:       "https://api.example.com/notify",
		BaseURL:         srv.URL,
		HTTPClient:      client,
	})
	if err != nil {
		t.Fatalf("NewWechatPayGateway: %v", err)
	}

	db := newPaymentTestDB(t, true)
	svc, err := NewPaymentService(db, EPaymentConfig{}, nil)
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	svc.RegisterGateway(gw)
	ctx := context.Background()

	createPaid := func(idem string, amount int64) *EPaymentOrder {
		ord, err := svc.CreatePayment(ctx, ECreatePaymentInput{
			UserID: "u-rfd", IdempotencyKey: idem, AmountFen: amount, Channel: ChannelWechatPay, Description: "Test",
		})
		if err != nil {
			t.Fatalf("CreatePayment(%s): %v", idem, err)
		}
		plain := fmt.Sprintf(`{"appid":"wx-app-rfd","mchid":"1900000099","out_trade_no":%q,"transaction_id":"WX-1","trade_state":"SUCCESS","amount":{"total":%d,"currency":"CNY"}}`, ord.OrderNo, amount)
		hdrs, body := signWechatTestNotify(t, wxPriv, apiV3Key, "PUB_KEY_ID_RFD", plain, "transaction", "123456789012")
		paid, err := svc.HandlePaymentNotify(ctx, ChannelWechatPay, hdrs, body)
		if err != nil {
			t.Fatalf("HandlePaymentNotify: %v", err)
		}
		return paid
	}

	// 1. 网络超时 -> 保持 pending 且保留 refunded_fen 预占，不能回滚；后续收到微信成功回调能收敛为 success。
	ordTimeout := createPaid("idem-timeout", 1000)
	sleepBeforeReply.Store(true)
	_, err = svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: ordTimeout.OrderNo, RefundNo: "RFD-TIMEOUT", AmountFen: 600})
	sleepBeforeReply.Store(false)
	assertPaymentCode(t, err, CodePaymentChannelError)
	if IsDefiniteChannelReject(err) {
		t.Fatalf("timeout error must not be definite reject")
	}
	gotOrd, _ := svc.GetOrder(ctx, ordTimeout.OrderNo)
	if gotOrd.RefundedFen != 600 {
		t.Fatalf("timeout should keep reserved refunded_fen=600, got %d", gotOrd.RefundedFen)
	}
	refunds, _ := svc.ListRefunds(ctx, ordTimeout.OrderNo)
	if len(refunds) != 1 || refunds[0].Status != RefundStatusPending {
		t.Fatalf("timeout should keep refund pending, got %+v", refunds)
	}
	// 收到成功回调收敛
	rfdPlain := fmt.Sprintf(`{"mchid":"1900000099","out_trade_no":%q,"out_refund_no":"RFD-TIMEOUT","refund_id":"WX-RFD-TO","refund_status":"SUCCESS","amount":{"refund":600,"currency":"CNY"}}`, ordTimeout.OrderNo)
	rfdHdrs, rfdBody := signWechatTestNotify(t, wxPriv, apiV3Key, "PUB_KEY_ID_RFD", rfdPlain, "refund", "123456789012")
	converged, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, rfdHdrs, rfdBody)
	if err != nil || converged.Status != RefundStatusSuccess {
		t.Fatalf("notify convergence after timeout failed: %+v err=%v", converged, err)
	}

	// 2. HTTP 408 / 429 / 500 均属于不确定错误，保留 pending 与预占额度。
	for _, code := range []int{http.StatusRequestTimeout, http.StatusTooManyRequests, http.StatusInternalServerError} {
		ord := createPaid(fmt.Sprintf("idem-uncertain-%d", code), 500)
		nextHTTPStatus.Store(int32(code))
		rfdNo := fmt.Sprintf("RFD-UNC-%d", code)
		_, err := svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: ord.OrderNo, RefundNo: rfdNo, AmountFen: 500})
		assertPaymentCode(t, err, CodePaymentChannelError)
		if IsDefiniteChannelReject(err) {
			t.Fatalf("HTTP %d must not be definite reject", code)
		}
		o, _ := svc.GetOrder(ctx, ord.OrderNo)
		if o.RefundedFen != 500 {
			t.Fatalf("HTTP %d should keep refunded_fen=500, got %d", code, o.RefundedFen)
		}
		rs, _ := svc.ListRefunds(ctx, ord.OrderNo)
		if len(rs) != 1 || rs[0].Status != RefundStatusPending {
			t.Fatalf("HTTP %d should keep refund pending, got %+v", code, rs)
		}
	}

	// 3. HTTP 400 明确业务拒绝 -> 立即回滚 refunded_fen 并将退款单置为 failed。
	ord400 := createPaid("idem-400", 800)
	nextHTTPStatus.Store(http.StatusBadRequest)
	_, err = svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: ord400.OrderNo, RefundNo: "RFD-400", AmountFen: 800})
	assertPaymentCode(t, err, CodePaymentChannelError)
	if !IsDefiniteChannelReject(err) {
		t.Fatalf("HTTP 400 must be definite reject")
	}
	o400, _ := svc.GetOrder(ctx, ord400.OrderNo)
	if o400.RefundedFen != 0 {
		t.Fatalf("HTTP 400 should roll back refunded_fen to 0, got %d", o400.RefundedFen)
	}
	rs400, _ := svc.ListRefunds(ctx, ord400.OrderNo)
	if len(rs400) != 1 || rs400[0].Status != RefundStatusFailed {
		t.Fatalf("HTTP 400 should mark refund failed, got %+v", rs400)
	}
}

func TestAlipayRefundErrorClassification_SubCodeVsSystemError(t *testing.T) {
	_, appPrivPEM, _ := generateTestRSAKeys(t)
	aliPriv, _, aliPubPEM := generateTestRSAKeys(t)

	var respNode atomic.Value
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_ = r.ParseForm()
		w.Header().Set("Content-Type", "application/json")
		node := respNode.Load().(string)
		digest := sha256.Sum256([]byte(node))
		sig, _ := rsa.SignPKCS1v15(rand.Reader, aliPriv, crypto.SHA256, digest[:])
		_, _ = fmt.Fprintf(w, `{"alipay_trade_refund_response":%s,"sign":%q}`, node, base64.StdEncoding.EncodeToString(sig))
	}))
	defer srv.Close()

	gw, err := NewAlipayGateway(EAlipayConfig{
		AppID: "2021000000000002", PrivateKeyPEM: appPrivPEM, AlipayPublicKeyPEM: aliPubPEM,
		NotifyURL: "https://api.example.com/notify", GatewayURL: srv.URL, HTTPClient: srv.Client(),
	})
	if err != nil {
		t.Fatalf("NewAlipayGateway: %v", err)
	}

	// 明确业务拒绝（ACQ.TRADE_HAS_CLOSE）-> DefiniteReject = true
	respNode.Store(`{"code":"40004","msg":"Business Failed","sub_code":"ACQ.TRADE_HAS_CLOSE","sub_msg":"交易已关闭"}`)
	_, err = gw.CreateRefund(context.Background(), ECreateRefundRequest{OrderNo: "O1", RefundNo: "R1", RefundAmountFen: 100})
	assertPaymentCode(t, err, CodePaymentChannelError)
	if !IsDefiniteChannelReject(err) {
		t.Fatalf("ACQ.TRADE_HAS_CLOSE should be definite reject")
	}

	// 系统异常（ACQ.SYSTEM_ERROR / code 20000）-> DefiniteReject = false
	for _, node := range []string{
		`{"code":"40004","msg":"Business Failed","sub_code":"ACQ.SYSTEM_ERROR","sub_msg":"系统繁忙"}`,
		`{"code":"20000","msg":"Service Currently Unavailable","sub_code":"isp.unknow-error","sub_msg":"服务暂不可用"}`,
	} {
		respNode.Store(node)
		_, err = gw.CreateRefund(context.Background(), ECreateRefundRequest{OrderNo: "O1", RefundNo: "R2", RefundAmountFen: 100})
		assertPaymentCode(t, err, CodePaymentChannelError)
		if IsDefiniteChannelReject(err) {
			t.Fatalf("uncertain alipay error %s must not be definite reject", node)
		}
	}
}

// P0-2: 文件型 SQLite 多连接并发申请部分退款，验证数据库原子 CAS 与 CHECK 约束彻底防止超退。
func TestConcurrentRefund_FileSQLiteMultiConnPreventsOverRefund(t *testing.T) {
	db := newFileSQLiteTestDB(t, 8)
	svc, err := NewPaymentService(db, EPaymentConfig{}, nil)
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	gw := &mockGateway{channel: ChannelWechatPay}
	svc.RegisterGateway(gw)

	order := seedPaidOrder(t, svc, gw, "idem-conc-rfd", 1000)

	const workers = 10
	const eachFen = 300 // 最多只允许 3 笔成功（900 <= 1000），第 4 笔 1200 > 1000 必败
	var (
		wg        sync.WaitGroup
		succeeded atomic.Int32
		exceeded  atomic.Int32
		otherErrs atomic.Int32
	)
	start := make(chan struct{})
	for i := 0; i < workers; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			<-start
			_, err := svc.CreateRefund(context.Background(), ECreateRefundInput{
				OrderNo:   order.OrderNo,
				RefundNo:  fmt.Sprintf("RFD-CONC-%02d", idx),
				AmountFen: eachFen,
			})
			if err == nil {
				succeeded.Add(1)
				return
			}
			if ee, ok := eapierrors.As(err); ok && ee.Code == CodePaymentRefundExceed {
				exceeded.Add(1)
				return
			}
			t.Logf("worker %d err: %v", idx, err)
			otherErrs.Add(1)
		}(i)
	}
	close(start)
	wg.Wait()

	if succeeded.Load() != 3 || exceeded.Load() != workers-3 {
		t.Fatalf("expected exactly 3 succeeded and %d exceeded, got succeeded=%d exceeded=%d other=%d",
			workers-3, succeeded.Load(), exceeded.Load(), otherErrs.Load())
	}
	if otherErrs.Load() != 0 {
		t.Fatalf("unexpected non-exceed errors: %d", otherErrs.Load())
	}
	finalOrd, err := svc.GetOrder(context.Background(), order.OrderNo)
	if err != nil {
		t.Fatalf("GetOrder: %v", err)
	}
	wantRefunded := int64(succeeded.Load()) * eachFen
	if finalOrd.RefundedFen != wantRefunded || finalOrd.RefundedFen > finalOrd.AmountFen {
		t.Fatalf("order refunded_fen mismatch: got %d, want %d (amount=%d)", finalOrd.RefundedFen, wantRefunded, finalOrd.AmountFen)
	}
}

// P0-2: 并发重复失败退款回调必须严格只回滚一次，防止双回滚导致 refunded_fen 被多扣。
func TestConcurrentRefundFailedNotify_PreventsDoubleRollback(t *testing.T) {
	db := newFileSQLiteTestDB(t, 8)
	svc, err := NewPaymentService(db, EPaymentConfig{}, nil)
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	gw := &mockGateway{channel: ChannelWechatPay}
	svc.RegisterGateway(gw)

	ctx := context.Background()
	order := seedPaidOrder(t, svc, gw, "idem-dbl-rb", 1000)

	// 先成功 1 笔 400 分，再发起第 2 笔 300 分（pending，此时订单 refunded_fen = 700, status = refund）。
	if _, err := svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: order.OrderNo, RefundNo: "RFD-OK-400", AmountFen: 400}); err != nil {
		t.Fatalf("CreateRefund 1: %v", err)
	}
	gw.refundNotify = &ERefundNotifyResult{
		OrderNo: order.OrderNo, RefundNo: "RFD-OK-400", ChannelRefundNo: "WX-OK-400",
		RefundAmountFen: 400, Status: RefundStatusSuccess, RawBody: "ok",
	}
	if _, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}")); err != nil {
		t.Fatalf("HandleRefundNotify 1: %v", err)
	}

	if _, err := svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: order.OrderNo, RefundNo: "RFD-FAIL-300", AmountFen: 300}); err != nil {
		t.Fatalf("CreateRefund 2: %v", err)
	}
	gw.refundNotify = &ERefundNotifyResult{
		OrderNo: order.OrderNo, RefundNo: "RFD-FAIL-300", ChannelRefundNo: "WX-FAIL-300",
		RefundAmountFen: 300, Status: RefundStatusFailed, RawBody: "failed",
	}

	const workers = 10
	var wg sync.WaitGroup
	errs := make(chan error, workers)
	start := make(chan struct{})
	for i := 0; i < workers; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			<-start
			_, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
			if err != nil {
				errs <- err
			}
		}()
	}
	close(start)
	wg.Wait()
	close(errs)
	for err := range errs {
		t.Fatalf("concurrent failed notify returned error: %v", err)
	}

	finalOrd, err := svc.GetOrder(ctx, order.OrderNo)
	if err != nil {
		t.Fatalf("GetOrder: %v", err)
	}
	// 只能回滚 1 次 300 分，结果必须精确为 400（若是双回滚就会变成 100 或 0）。
	if finalOrd.RefundedFen != 400 {
		t.Fatalf("double rollback detected! refunded_fen = %d, want 400", finalOrd.RefundedFen)
	}
	if finalOrd.Status != OrderStatusRefund {
		t.Fatalf("order status = %q, want %q", finalOrd.Status, OrderStatusRefund)
	}
}

// P0-2: 验证数据库层 CHECK (refunded_fen >= 0 AND refunded_fen <= amount_fen) 约束生效。
func TestPaymentSQLMigration_RefundedCheckConstraint(t *testing.T) {
	db := newPaymentTestDB(t, true)
	svc, _ := NewPaymentService(db, EPaymentConfig{}, nil)
	gw := &mockGateway{channel: ChannelWechatPay}
	svc.RegisterGateway(gw)
	order := seedPaidOrder(t, svc, gw, "idem-chk", 500)

	if err := db.Exec("UPDATE payment_orders SET refunded_fen = 501 WHERE id = ?", order.ID).Error; err == nil {
		t.Fatalf("expected CHECK constraint failure when refunded_fen > amount_fen")
	}
	if err := db.Exec("UPDATE payment_orders SET refunded_fen = -1 WHERE id = ?", order.ID).Error; err == nil {
		t.Fatalf("expected CHECK constraint failure when refunded_fen < 0")
	}
}

// P1-5: 退款回调事务内强制校验跨渠道、订单号与退款金额，不符返回 PAYMENT_VERIFY_FAILED。
func TestHandleRefundNotify_ValidatesChannelOrderNoAndAmount(t *testing.T) {
	db := newPaymentTestDB(t, true)
	svc, _ := NewPaymentService(db, EPaymentConfig{}, nil)
	wxGW := &mockGateway{channel: ChannelWechatPay}
	aliGW := &mockGateway{channel: ChannelAlipay}
	svc.RegisterGateway(wxGW)
	svc.RegisterGateway(aliGW)

	ctx := context.Background()
	order := seedPaidOrder(t, svc, wxGW, "idem-rfd-verify", 1000)
	if _, err := svc.CreateRefund(ctx, ECreateRefundInput{OrderNo: order.OrderNo, RefundNo: "RFD-VFY-1", AmountFen: 400}); err != nil {
		t.Fatalf("CreateRefund: %v", err)
	}

	// 1. 跨渠道伪造（微信订单走支付宝退款回调入口，即使 notify.OrderNo 为空也必须在锁单后拦截）
	aliGW.refundNotify = &ERefundNotifyResult{
		OrderNo: "", RefundNo: "RFD-VFY-1", RefundAmountFen: 400, Status: RefundStatusSuccess,
	}
	_, err := svc.HandleRefundNotify(ctx, ChannelAlipay, http.Header{}, []byte("{}"))
	assertPaymentCode(t, err, CodePaymentVerifyFailed)

	// 2. 订单号不匹配
	wxGW.refundNotify = &ERefundNotifyResult{
		OrderNo: "ORD-OTHER", RefundNo: "RFD-VFY-1", RefundAmountFen: 400, Status: RefundStatusSuccess,
	}
	_, err = svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	assertPaymentCode(t, err, CodePaymentVerifyFailed)

	// 3. 退款金额篡改
	wxGW.refundNotify = &ERefundNotifyResult{
		OrderNo: order.OrderNo, RefundNo: "RFD-VFY-1", RefundAmountFen: 399, Status: RefundStatusSuccess,
	}
	_, err = svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	assertPaymentCode(t, err, CodePaymentVerifyFailed)

	// 确认退款单仍为 pending，未被非法推进。
	rs, _ := svc.ListRefunds(ctx, order.OrderNo)
	if len(rs) != 1 || rs[0].Status != RefundStatusPending {
		t.Fatalf("refund should remain pending after rejected notifies, got %+v", rs)
	}

	// 4. 全部匹配时正常推进成功。
	wxGW.refundNotify = &ERefundNotifyResult{
		OrderNo: order.OrderNo, RefundNo: "RFD-VFY-1", RefundAmountFen: 400, Status: RefundStatusSuccess,
	}
	okRfd, err := svc.HandleRefundNotify(ctx, ChannelWechatPay, http.Header{}, []byte("{}"))
	if err != nil || okRfd.Status != RefundStatusSuccess {
		t.Fatalf("valid refund notify should succeed: %+v err=%v", okRfd, err)
	}
}

// P2-2 & P3-2: 微信回调严格校验 appid/mchid/currency，且非 12 字节 GCM nonce 返回错误而非 panic。
func TestWechatPayNotify_StrictIdentityCurrencyAndNonceLengthGuard(t *testing.T) {
	_, mchPrivPEM, _ := generateTestRSAKeys(t)
	wxPriv, _, wxPubPEM := generateTestRSAKeys(t)
	apiV3Key := "0123456789abcdef0123456789abcdef"

	gw, err := NewWechatPayGateway(EWechatPayConfig{
		AppID: "wx-strict-app", MchID: "1900000088", CertSerialNo: "S1", APIV3Key: apiV3Key,
		APIClientKeyPEM: mchPrivPEM, PublicKeyID: "PUB_STRICT", PublicKeyPEM: wxPubPEM,
		NotifyURL: "https://api.example.com/notify",
	})
	if err != nil {
		t.Fatalf("NewWechatPayGateway: %v", err)
	}
	ctx := context.Background()

	// VerifyNotify 缺 appid / 缺 mchid / 缺 currency / 非 CNY 均必须失败。
	badPayPayloads := []struct {
		name    string
		payload string
	}{
		{"missing_appid", `{"mchid":"1900000088","out_trade_no":"O1","trade_state":"SUCCESS","amount":{"total":100,"currency":"CNY"}}`},
		{"missing_mchid", `{"appid":"wx-strict-app","out_trade_no":"O1","trade_state":"SUCCESS","amount":{"total":100,"currency":"CNY"}}`},
		{"missing_currency", `{"appid":"wx-strict-app","mchid":"1900000088","out_trade_no":"O1","trade_state":"SUCCESS","amount":{"total":100}}`},
		{"non_cny_currency", `{"appid":"wx-strict-app","mchid":"1900000088","out_trade_no":"O1","trade_state":"SUCCESS","amount":{"total":100,"currency":"USD"}}`},
	}
	for _, tc := range badPayPayloads {
		t.Run("pay_"+tc.name, func(t *testing.T) {
			hdrs, body := signWechatTestNotify(t, wxPriv, apiV3Key, "PUB_STRICT", tc.payload, "transaction", "123456789012")
			_, err := gw.VerifyNotify(ctx, hdrs, body)
			assertPaymentCode(t, err, CodePaymentVerifyFailed)
		})
	}

	// VerifyRefundNotify 缺 mchid 或非 CNY 必须失败；mchid 匹配且 currency 为空或 CNY 时允许通过。
	badRefundPayloads := []struct {
		name    string
		payload string
	}{
		{"missing_mchid", `{"out_trade_no":"O1","out_refund_no":"R1","refund_status":"SUCCESS","amount":{"refund":100,"currency":"CNY"}}`},
		{"wrong_mchid", `{"mchid":"9999999999","out_trade_no":"O1","out_refund_no":"R1","refund_status":"SUCCESS","amount":{"refund":100,"currency":"CNY"}}`},
		{"non_cny_currency", `{"mchid":"1900000088","out_trade_no":"O1","out_refund_no":"R1","refund_status":"SUCCESS","amount":{"refund":100,"currency":"USD"}}`},
	}
	for _, tc := range badRefundPayloads {
		t.Run("refund_"+tc.name, func(t *testing.T) {
			hdrs, body := signWechatTestNotify(t, wxPriv, apiV3Key, "PUB_STRICT", tc.payload, "refund", "123456789012")
			_, err := gw.VerifyRefundNotify(ctx, hdrs, body)
			assertPaymentCode(t, err, CodePaymentVerifyFailed)
		})
	}
	// mchid 匹配且无 currency 字段（微信退款回调部分报文不带 currency）应通过。
	okRefundHdrs, okRefundBody := signWechatTestNotify(t, wxPriv, apiV3Key, "PUB_STRICT",
		`{"mchid":"1900000088","out_trade_no":"O1","out_refund_no":"R1","refund_status":"SUCCESS","amount":{"refund":100}}`,
		"refund", "123456789012")
	rfdRes, err := gw.VerifyRefundNotify(ctx, okRefundHdrs, okRefundBody)
	if err != nil || rfdRes.RefundAmountFen != 100 {
		t.Fatalf("valid refund notify without currency should pass: %+v err=%v", rfdRes, err)
	}

	// P3-2: 非 12 字节 GCM nonce 不得 panic，必须返回错误。
	for _, badNonce := range []string{"", "short", "1234567890123456"} {
		if _, err := decryptWechatResource([]byte(apiV3Key), base64.StdEncoding.EncodeToString([]byte("ciphertext-bytes-12345")), badNonce, "transaction"); err == nil {
			t.Fatalf("expected error for invalid GCM nonce %q", badNonce)
		}
	}
	// 端到端通过 VerifyNotify 传入错误长度 nonce，确保不 panic 并返回 PAYMENT_VERIFY_FAILED。
	badNonceBody, _ := json.Marshal(map[string]any{
		"resource": map[string]string{
			"algorithm":       "AEAD_AES_256_GCM",
			"ciphertext":      base64.StdEncoding.EncodeToString([]byte("dummy-cipher-payload")),
			"associated_data": "transaction",
			"nonce":           "too-short",
		},
	})
	ts := strconv.FormatInt(time.Now().Unix(), 10)
	msg := ts + "\n" + "n1" + "\n" + string(badNonceBody) + "\n"
	digest := sha256.Sum256([]byte(msg))
	sigBytes, _ := rsa.SignPKCS1v15(rand.Reader, wxPriv, crypto.SHA256, digest[:])
	badHdrs := http.Header{
		"Wechatpay-Serial":    {"PUB_STRICT"},
		"Wechatpay-Timestamp": {ts},
		"Wechatpay-Nonce":     {"n1"},
		"Wechatpay-Signature": {base64.StdEncoding.EncodeToString(sigBytes)},
	}
	_, err = gw.VerifyNotify(ctx, badHdrs, badNonceBody)
	assertPaymentCode(t, err, CodePaymentVerifyFailed)
}

// P2-3: 支付宝纯十进制元转分解析边界校验。
func TestParseYuanToFen_ExactDecimalAndRejectsInvalid(t *testing.T) {
	validCases := []struct {
		raw  string
		want int64
	}{
		{"0", 0},
		{"0.00", 0},
		{"0.01", 1},
		{"0.1", 10},
		{"1", 100},
		{"12.34", 1234},
		{"19.99", 1999},
		{"1000000", MaxAmountFen},
		{"1000000.00", MaxAmountFen},
		{"  0012.5 ", 1250},
	}
	for _, tc := range validCases {
		got, err := parseYuanToFen(tc.raw)
		if err != nil || got != tc.want {
			t.Fatalf("parseYuanToFen(%q) = (%d, %v), want (%d, nil)", tc.raw, got, err, tc.want)
		}
	}

	invalidCases := []string{
		"",
		"   ",
		"-1",
		"-0.01",
		"+1.00",
		"1.234",
		"0.001",
		"1e2",
		"1E+2",
		"NaN",
		"Inf",
		".50",
		"10.",
		"1000000.01",
		"1000001",
		"99999999999999999999999999",
		"12.3a",
	}
	for _, raw := range invalidCases {
		if got, err := parseYuanToFen(raw); err == nil {
			t.Fatalf("parseYuanToFen(%q) expected error, got %d", raw, got)
		}
	}
}

// P2-4 & P3-4: 迁移文件不含 StatementBegin/StatementEnd，且 Migrate 复用 eapi/migrations 并拒绝空 driver。
func TestPaymentMigrate_RejectsEmptyDriverAndNoGooseStatementBlock(t *testing.T) {
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{
		Logger: logger.Default.LogMode(logger.Silent),
	})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("db.DB(): %v", err)
	}
	t.Cleanup(func() { _ = sqlDB.Close() })

	if err := Migrate(context.Background(), sqlDB, ""); err == nil {
		t.Fatalf("Migrate with empty driver must fail")
	}
	if err := Migrate(context.Background(), sqlDB, "   "); err == nil {
		t.Fatalf("Migrate with whitespace driver must fail")
	}
	if err := Migrate(context.Background(), sqlDB, "mysql"); err == nil {
		t.Fatalf("Migrate with unsupported driver must fail")
	}

	for _, path := range []string{"sql/0001_payment_init.sql", "sql/pg/0001_payment_init.sql"} {
		data, err := embeddedMigrations.ReadFile(path)
		if err != nil {
			t.Fatalf("read embedded %s: %v", path, err)
		}
		text := string(data)
		if strings.Contains(text, "StatementBegin") || strings.Contains(text, "StatementEnd") {
			t.Fatalf("%s must not contain goose StatementBegin/StatementEnd", path)
		}
		if !strings.Contains(text, "CHECK (refunded_fen >= 0 AND refunded_fen <= amount_fen)") {
			t.Fatalf("%s missing refunded_fen CHECK constraint", path)
		}
	}
}

type blockingCreateGateway struct {
	mockGateway
	entered chan struct{}
	release chan struct{}
	once    sync.Once
}

func (g *blockingCreateGateway) CreateNativeOrder(ctx context.Context, req ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error) {
	g.once.Do(func() { close(g.entered) })
	<-g.release
	return g.mockGateway.CreateNativeOrder(ctx, req)
}

// P2-6: 并发同幂等键下单，首请求仍在调渠道（CodeURL == ""）时，竞争请求绝不返回空 CodeURL，而是返回 409 PAYMENT_INVALID_STATE。
func TestCreatePayment_ConcurrentSameIdempotencyKeyNeverReturnsEmptyCodeURL(t *testing.T) {
	db := newFileSQLiteTestDB(t, 8)
	svc, err := NewPaymentService(db, EPaymentConfig{OrderTTL: 15 * time.Minute}, nil)
	if err != nil {
		t.Fatalf("NewPaymentService: %v", err)
	}
	gw := &blockingCreateGateway{
		mockGateway: mockGateway{channel: ChannelWechatPay},
		entered:     make(chan struct{}),
		release:     make(chan struct{}),
	}
	svc.RegisterGateway(gw)

	input := ECreatePaymentInput{
		UserID:         "u-race",
		IdempotencyKey: "idem-race-empty-url",
		AmountFen:      500,
		Channel:        ChannelWechatPay,
		Description:    "Race Test",
	}

	var firstOrder *EPaymentOrder
	var firstErr error
	var wg sync.WaitGroup
	wg.Add(1)
	go func() {
		defer wg.Done()
		firstOrder, firstErr = svc.CreatePayment(context.Background(), input)
	}()

	// 等待首个请求已落库占坑且阻塞在渠道 CreateNativeOrder（此时 DB 中 CodeURL 为空）。
	<-gw.entered

	// 第二个请求到达，无论走预查还是唯一键冲突回查，都不得返回空 CodeURL，必须返回 409 PAYMENT_INVALID_STATE。
	racedOrder, racedErr := svc.CreatePayment(context.Background(), input)
	if racedOrder != nil {
		t.Fatalf("concurrent request while creating must not return order with empty CodeURL, got %+v", racedOrder)
	}
	assertPaymentCode(t, racedErr, CodePaymentInvalidState)
	if ee, ok := eapierrors.As(racedErr); !ok || ee.HTTPStatus != http.StatusConflict {
		t.Fatalf("expected HTTP 409 Conflict, got %v", racedErr)
	}

	// 放行首请求，确认首请求成功写入非空 CodeURL，此后再次重放能正常复用。
	close(gw.release)
	wg.Wait()
	if firstErr != nil || firstOrder == nil || firstOrder.CodeURL == "" {
		t.Fatalf("first CreatePayment failed: order=%+v err=%v", firstOrder, firstErr)
	}

	reused, err := svc.CreatePayment(context.Background(), input)
	if err != nil || reused.OrderNo != firstOrder.OrderNo || reused.CodeURL != firstOrder.CodeURL {
		t.Fatalf("subsequent idempotent reuse failed: order=%+v err=%v", reused, err)
	}

	// 并发冲刺测试：10 个 goroutine 同时发起同幂等键下单，必触发唯一键冲突回查路径；
	// 任一返回 nil error 的请求都必须拿到非空 CodeURL，其余只能返回 409 PAYMENT_INVALID_STATE。
	raceGW := &blockingCreateGateway{
		mockGateway: mockGateway{channel: ChannelWechatPay},
		entered:     make(chan struct{}),
		release:     make(chan struct{}),
	}
	svc.RegisterGateway(raceGW)
	raceInput := ECreatePaymentInput{
		UserID:         "u-race-burst",
		IdempotencyKey: "idem-race-burst",
		AmountFen:      800,
		Channel:        ChannelWechatPay,
		Description:    "Race Burst",
	}
	const burst = 10
	var (
		bwg          sync.WaitGroup
		okCount      atomic.Int32
		conflictCnt  atomic.Int32
		emptyURLCnt  atomic.Int32
		unexpectedCt atomic.Int32
	)
	start := make(chan struct{})
	for i := 0; i < burst; i++ {
		bwg.Add(1)
		go func() {
			defer bwg.Done()
			<-start
			ord, err := svc.CreatePayment(context.Background(), raceInput)
			if err == nil {
				if ord == nil || ord.CodeURL == "" {
					emptyURLCnt.Add(1)
				} else {
					okCount.Add(1)
				}
				return
			}
			if ee, ok := eapierrors.As(err); ok && ee.Code == CodePaymentInvalidState && ee.HTTPStatus == http.StatusConflict {
				conflictCnt.Add(1)
				return
			}
			unexpectedCt.Add(1)
		}()
	}
	close(start)
	<-raceGW.entered
	// 稍候让竞争请求完成唯一键冲突回查后再释放首请求。
	time.Sleep(20 * time.Millisecond)
	close(raceGW.release)
	bwg.Wait()

	if emptyURLCnt.Load() != 0 {
		t.Fatalf("must never return empty CodeURL under concurrency, got %d", emptyURLCnt.Load())
	}
	if okCount.Load() != 1 || conflictCnt.Load() != burst-1 || unexpectedCt.Load() != 0 {
		t.Fatalf("burst race mismatch: ok=%d conflict=%d unexpected=%d", okCount.Load(), conflictCnt.Load(), unexpectedCt.Load())
	}
}
