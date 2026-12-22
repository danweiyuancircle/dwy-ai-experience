package notify

import (
	"crypto/hmac"
	"crypto/sha256"
	"crypto/x509"
	"encoding/asn1"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
)

const (
	ascMaxBodyBytes             = 64 * 1024
	appleMaxBodyBytes           = 256 * 1024
	appleMaxSignedPayloadBytes  = 128 * 1024
	defaultASCWebhookPath       = "/webhooks/app-store-connect/:app_id"
	defaultAppleWebhookPath     = "/webhooks/foundations/apple/:app_id"
)

var (
	// Apple App Store Server Notifications V2 官方证书扩展 OID：
	// 叶证书必须包含 1.2.840.113635.100.6.11.1，中间证书必须包含 1.2.840.113635.100.6.2.1。
	appleLeafCertOID         = asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 11, 1}
	appleIntermediateCertOID = asn1.ObjectIdentifier{1, 2, 840, 113635, 100, 6, 2, 1}
)

var ascSupportedEvents = map[string]struct {
	label        string
	instanceType string
}{
	"appStoreVersionAppVersionStateUpdated": {label: "版本审核状态", instanceType: "appStoreVersions"},
	"buildUploadStateUpdated":               {label: "构建上传状态", instanceType: "buildUploads"},
}

var ascStateLabels = map[string]string{
	"PREPARE_FOR_SUBMISSION":        "准备提交",
	"READY_FOR_REVIEW":              "准备送审",
	"WAITING_FOR_REVIEW":            "等待审核",
	"IN_REVIEW":                     "审核中",
	"WAITING_FOR_EXPORT_COMPLIANCE": "等待出口合规处理",
	"PENDING_CONTRACT":              "等待协议处理",
	"REJECTED":                      "审核被拒",
	"METADATA_REJECTED":             "元数据被拒",
	"DEVELOPER_REJECTED":            "开发者撤回",
	"INVALID_BINARY":                "构建无效",
	"PENDING_DEVELOPER_RELEASE":     "审核通过，等待开发者发布",
	"PENDING_APPLE_RELEASE":         "等待 Apple 发布",
	"PROCESSING_FOR_APP_STORE":      "正在处理上架",
	"READY_FOR_SALE":                "已上架",
	"READY_FOR_DISTRIBUTION":        "可供分发",
	"REMOVED_FROM_SALE":             "已下架",
	"DEVELOPER_REMOVED_FROM_SALE":   "开发者已下架",
	"REPLACED_WITH_NEW_VERSION":     "已被新版本替代",
	"ACCEPTED":                      "上传已接收",
	"PROCESSING":                    "上传处理中",
	"COMPLETE":                      "上传处理完成",
	"FAILED":                        "上传处理失败",
}

// EASCAppConfig 定义单个 App Store Connect 应用的显示名称与独立 HMAC-SHA256 密钥。
type EASCAppConfig struct {
	Name   string
	Secret string
}

// EASCWebhookConfig 定义 App Store Connect Webhook 路由与应用映射配置。
type EASCWebhookConfig struct {
	Path   string
	Apps   map[string]EASCAppConfig
	Events []string
}

// EAppleNotificationAppConfig 定义单个 App Store Server Notifications V2 应用的身份和根证书。
// RootCertificates 支持 DER 原始字节或 PEM 编码证书。
type EAppleNotificationAppConfig struct {
	Name             string
	BundleID         string
	Environment      string // "Production" 或 "Sandbox"
	AppAppleID       *int64 // Production 环境必填
	RootCertificates [][]byte
	// VerifyTime 可选，仅用于离线证书链测试指定验签时间点；为 nil 时使用当前时间。
	VerifyTime func() time.Time
}

// EAppleNotificationsConfig 定义多个独立 App 的 Server Notifications V2 接入配置。
type EAppleNotificationsConfig struct {
	Path   string
	Apps   map[string]EAppleNotificationAppConfig
	Events []string
}

// EAppleWebhooksConfig 组合 ASC Webhook 与 App Store Server Notifications V2 配置；未配置的来源不挂载路由。
type EAppleWebhooksConfig struct {
	AppStoreConnect    *EASCWebhookConfig
	AppleNotifications *EAppleNotificationsConfig
}

// EAppleWebhooksSinks 按来源注入事件消费 Sink。
type EAppleWebhooksSinks struct {
	AppStoreConnect    EventSink
	AppleNotifications EventSink
}

// EVerifiedAppleNotification 是通过 x5c 证书链与嵌套 JWS 完整验签后的 Apple 通知模型。
type EVerifiedAppleNotification struct {
	NotificationID   string     `json:"notification_id"`
	BundleID         string     `json:"bundle_id"`
	Environment      string     `json:"environment"`
	NotificationType string     `json:"notification_type"`
	Subtype          string     `json:"subtype,omitempty"`
	SignedAt         *time.Time `json:"signed_at,omitempty"`
	ProductID        string     `json:"product_id,omitempty"`
	TransactionID    string     `json:"transaction_id,omitempty"`
	OriginalTxID     string     `json:"original_transaction_id,omitempty"`
	AutoRenewStatus  *int       `json:"auto_renew_status,omitempty"`
}

// EAppleNotificationVerifier 对 App Store Server Notifications V2 JWS 执行 x5c 证书链校验与嵌套载荷验签。
type EAppleNotificationVerifier struct {
	cfg      EAppleNotificationAppConfig
	rootPool *x509.CertPool
	now      func() time.Time
}

// NewAppleNotificationVerifier 构造 Apple V2 通知验签器，预加载并校验全部配置根证书。
func NewAppleNotificationVerifier(cfg EAppleNotificationAppConfig) (*EAppleNotificationVerifier, error) {
	if strings.TrimSpace(cfg.BundleID) == "" {
		return nil, errors.New("notify: apple bundle_id is required")
	}
	if cfg.Environment == "" {
		cfg.Environment = "Production"
	}
	if cfg.Environment != "Production" && cfg.Environment != "Sandbox" {
		return nil, errors.New("notify: apple environment must be Production or Sandbox")
	}
	if cfg.Environment == "Production" && (cfg.AppAppleID == nil || *cfg.AppAppleID <= 0) {
		return nil, errors.New("notify: production apple notifications require app_apple_id")
	}
	if len(cfg.RootCertificates) == 0 {
		return nil, errors.New("notify: at least one root certificate is required")
	}

	pool := x509.NewCertPool()
	loaded := 0
	for _, raw := range cfg.RootCertificates {
		certs, err := parseCertBytes(raw)
		if err != nil {
			return nil, fmt.Errorf("notify: invalid root certificate: %w", err)
		}
		for _, cert := range certs {
			pool.AddCert(cert)
			loaded++
		}
	}
	if loaded == 0 {
		return nil, errors.New("notify: no valid root certificates loaded")
	}

	nowFn := cfg.VerifyTime
	if nowFn == nil {
		nowFn = time.Now
	}
	return &EAppleNotificationVerifier{
		cfg:      cfg,
		rootPool: pool,
		now:      nowFn,
	}, nil
}

// Verify 验签外层 signedPayload 以及可选嵌套的 signedTransactionInfo / signedRenewalInfo，
// 并核对 bundleId、environment、Production appAppleId 与交易关联关系。
func (v *EAppleNotificationVerifier) Verify(signedPayload string) (*EVerifiedAppleNotification, error) {
	if len(signedPayload) < 1 || len(signedPayload) > appleMaxSignedPayloadBytes {
		return nil, errors.New("apple_signature_invalid")
	}

	outerClaims, err := v.verifyJWS(signedPayload)
	if err != nil {
		return nil, err
	}

	notificationID := stringField(outerClaims, "notificationUUID")
	notificationType := stringField(outerClaims, "notificationType")
	subtype := stringField(outerClaims, "subtype")
	if notificationID == "" || notificationType == "" {
		return nil, errors.New("apple_notification_invalid")
	}

	var signedAt *time.Time
	if ms, ok := int64Field(outerClaims, "signedDate"); ok && ms > 0 {
		t := time.UnixMilli(ms).UTC()
		signedAt = &t
	}

	dataObj, _ := outerClaims["data"].(map[string]any)
	targetObj := dataObj
	if targetObj == nil {
		if summary, ok := outerClaims["summary"].(map[string]any); ok {
			targetObj = summary
		}
	}
	if targetObj == nil {
		return nil, errors.New("apple_notification_invalid")
	}

	bundleID := stringField(targetObj, "bundleId")
	env := stringField(targetObj, "environment")
	if bundleID != v.cfg.BundleID || env != v.cfg.Environment {
		return nil, errors.New("apple_notification_invalid")
	}
	if v.cfg.Environment == "Production" {
		appID, ok := int64Field(targetObj, "appAppleId")
		if !ok || appID != *v.cfg.AppAppleID {
			return nil, errors.New("apple_notification_invalid")
		}
	}

	out := &EVerifiedAppleNotification{
		NotificationID:   notificationID,
		BundleID:         bundleID,
		Environment:      env,
		NotificationType: notificationType,
		Subtype:          subtype,
		SignedAt:         signedAt,
	}

	var txOriginalID string
	if dataObj != nil {
		if signedTx := stringField(dataObj, "signedTransactionInfo"); signedTx != "" {
			txClaims, err := v.verifyJWS(signedTx)
			if err != nil {
				return nil, err
			}
			if stringField(txClaims, "bundleId") != bundleID || stringField(txClaims, "environment") != env {
				return nil, errors.New("apple_notification_invalid")
			}
			out.ProductID = stringField(txClaims, "productId")
			out.TransactionID = stringField(txClaims, "transactionId")
			txOriginalID = stringField(txClaims, "originalTransactionId")
			out.OriginalTxID = txOriginalID
		}

		if signedRenewal := stringField(dataObj, "signedRenewalInfo"); signedRenewal != "" {
			renClaims, err := v.verifyJWS(signedRenewal)
			if err != nil {
				return nil, err
			}
			renOrigID := stringField(renClaims, "originalTransactionId")
			if txOriginalID != "" && renOrigID != txOriginalID {
				return nil, errors.New("apple_notification_invalid")
			}
			if out.OriginalTxID == "" {
				out.OriginalTxID = renOrigID
			}
			if st, ok := int64Field(renClaims, "autoRenewStatus"); ok {
				val := int(st)
				out.AutoRenewStatus = &val
			}
		}
	}

	return out, nil
}

func (v *EAppleNotificationVerifier) verifyJWS(compact string) (jwt.MapClaims, error) {
	claims := jwt.MapClaims{}
	parser := jwt.NewParser(jwt.WithValidMethods([]string{"ES256"}))
	token, err := parser.ParseWithClaims(compact, claims, func(tok *jwt.Token) (any, error) {
		rawX5C, ok := tok.Header["x5c"]
		if !ok {
			return nil, errors.New("missing x5c header")
		}
		certs, err := parseX5CChain(rawX5C)
		if err != nil {
			return nil, err
		}
		leaf := certs[0]
		intermediates := x509.NewCertPool()
		for _, ic := range certs[1:] {
			intermediates.AddCert(ic)
		}
		chains, err := leaf.Verify(x509.VerifyOptions{
			Roots:         v.rootPool,
			Intermediates: intermediates,
			CurrentTime:   v.now(),
			KeyUsages:     []x509.ExtKeyUsage{x509.ExtKeyUsageAny},
		})
		if err != nil || len(chains) == 0 {
			return nil, errors.New("x5c certificate chain verification failed")
		}
		if err := verifyAppleCertChainOIDs(chains); err != nil {
			return nil, err
		}
		return leaf.PublicKey, nil
	})
	if err != nil || !token.Valid {
		return nil, errors.New("apple_signature_invalid")
	}
	return claims, nil
}

func verifyAppleCertChainOIDs(chains [][]*x509.Certificate) error {
	for _, chain := range chains {
		if len(chain) < 3 {
			continue
		}
		if !certHasExtensionOID(chain[0], appleLeafCertOID) {
			continue
		}
		if certHasExtensionOID(chain[1], appleIntermediateCertOID) {
			return nil
		}
	}
	return errors.New("x5c certificate chain missing required apple extension OIDs")
}

func certHasExtensionOID(cert *x509.Certificate, oid asn1.ObjectIdentifier) bool {
	for _, ext := range cert.Extensions {
		if ext.Id.Equal(oid) {
			return true
		}
	}
	return false
}

func parseX5CChain(raw any) ([]*x509.Certificate, error) {
	items, ok := raw.([]any)
	if !ok || len(items) < 2 || len(items) > 4 {
		return nil, errors.New("x5c chain requires 2 to 4 certificates")
	}
	certs := make([]*x509.Certificate, 0, len(items))
	for _, item := range items {
		b64, ok := item.(string)
		if !ok || b64 == "" {
			return nil, errors.New("invalid x5c entry")
		}
		der, err := base64.StdEncoding.DecodeString(b64)
		if err != nil {
			return nil, err
		}
		cert, err := x509.ParseCertificate(der)
		if err != nil {
			return nil, err
		}
		certs = append(certs, cert)
	}
	if certs[0].IsCA {
		return nil, errors.New("x5c leaf certificate must not be a CA")
	}
	return certs, nil
}

func parseCertBytes(raw []byte) ([]*x509.Certificate, error) {
	if len(raw) == 0 {
		return nil, errors.New("empty certificate bytes")
	}
	if bytesContainPEM(raw) {
		var certs []*x509.Certificate
		rest := raw
		for {
			block, next := pem.Decode(rest)
			if block == nil {
				break
			}
			if block.Type == "CERTIFICATE" {
				c, err := x509.ParseCertificate(block.Bytes)
				if err != nil {
					return nil, err
				}
				certs = append(certs, c)
			}
			rest = next
		}
		if len(certs) == 0 {
			return nil, errors.New("no certificate PEM blocks found")
		}
		return certs, nil
	}
	cert, err := x509.ParseCertificate(raw)
	if err != nil {
		return nil, err
	}
	return []*x509.Certificate{cert}, nil
}

func bytesContainPEM(b []byte) bool {
	return strings.Contains(string(b), "-----BEGIN CERTIFICATE-----")
}

// RegisterAppleWebhooks 按配置挂载 App Store Connect Webhook 与 App Store Server Notifications V2 路由。
func RegisterAppleWebhooks(router gin.IRoutes, cfg EAppleWebhooksConfig, sinks EAppleWebhooksSinks) error {
	if cfg.AppStoreConnect != nil {
		if err := registerASCWebhook(router, *cfg.AppStoreConnect, sinks.AppStoreConnect); err != nil {
			return err
		}
	}
	if cfg.AppleNotifications != nil {
		if err := registerAppleV2Webhook(router, *cfg.AppleNotifications, sinks.AppleNotifications); err != nil {
			return err
		}
	}
	return nil
}

func registerASCWebhook(router gin.IRoutes, cfg EASCWebhookConfig, sink EventSink) error {
	if sink == nil {
		return errors.New("notify: asc webhook sink must not be nil")
	}
	if len(cfg.Apps) == 0 {
		return errors.New("notify: asc webhook requires at least one app")
	}
	path := cfg.Path
	if path == "" {
		path = defaultASCWebhookPath
	}

	selectedEvents := map[string]struct{}{
		"appStoreVersionAppVersionStateUpdated": {},
		"buildUploadStateUpdated":               {},
		"webhookPingCreated":                    {},
	}
	if cfg.Events != nil {
		selectedEvents = make(map[string]struct{}, len(cfg.Events))
		for _, ev := range cfg.Events {
			selectedEvents[ev] = struct{}{}
		}
	}

	router.POST(path, func(c *gin.Context) {
		appID := c.Param("app_id")
		app, ok := cfg.Apps[appID]
		if !ok {
			c.JSON(http.StatusNotFound, gin.H{"detail": "Webhook is not configured"})
			return
		}

		raw, tooLarge, err := readBoundedBody(c.Request.Body, ascMaxBodyBytes)
		if tooLarge {
			c.JSON(http.StatusRequestEntityTooLarge, gin.H{"detail": "Webhook payload is too large"})
			return
		}
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid webhook event"})
			return
		}

		if !verifyASCSignature(app.Secret, c.GetHeader("x-apple-signature"), raw) {
			c.JSON(http.StatusUnauthorized, gin.H{"detail": "Invalid webhook signature"})
			return
		}

		var envelope struct {
			Data struct {
				Type       string `json:"type"`
				ID         string `json:"id"`
				Version    int    `json:"version"`
				Attributes struct {
					NewValue  string `json:"newValue"`
					OldValue  string `json:"oldValue"`
					NewState  string `json:"newState"`
					Timestamp string `json:"timestamp"`
				} `json:"attributes"`
				Relationships struct {
					Instance struct {
						Data struct {
							Type string `json:"type"`
							ID   string `json:"id"`
						} `json:"data"`
					} `json:"instance"`
				} `json:"relationships"`
			} `json:"data"`
		}
		if err := json.Unmarshal(raw, &envelope); err != nil || envelope.Data.Type == "" || envelope.Data.ID == "" {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid webhook event"})
			return
		}

		eventType := envelope.Data.Type
		eventID := envelope.Data.ID
		if _, allowed := selectedEvents[eventType]; !allowed {
			c.JSON(http.StatusOK, gin.H{"received": true, "ignored": true})
			return
		}

		var content string
		data := map[string]any{"app_id": appID}

		switch eventType {
		case "webhookPingCreated":
			content = strings.Join([]string{
				"App Store Connect · 官方连通测试",
				"应用：" + app.Name,
				"通知编号：" + eventID,
				fmt.Sprintf("后台：https://appstoreconnect.apple.com/apps/%s/distribution", appID),
			}, "\n")
		default:
			meta, supported := ascSupportedEvents[eventType]
			if !supported {
				c.JSON(http.StatusOK, gin.H{"received": true, "ignored": true})
				return
			}
			state := envelope.Data.Attributes.NewValue
			if eventType == "buildUploadStateUpdated" {
				state = envelope.Data.Attributes.NewState
			}
			inst := envelope.Data.Relationships.Instance.Data
			if state == "" || inst.ID == "" || inst.Type != meta.instanceType {
				c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid webhook event"})
				return
			}
			stateLabel := ascStateLabels[state]
			if stateLabel == "" {
				stateLabel = state
			}
			lines := []string{
				"App Store Connect · " + meta.label,
				"应用：" + app.Name,
				fmt.Sprintf("状态：%s (%s)", stateLabel, state),
			}
			if old := envelope.Data.Attributes.OldValue; old != "" {
				oldLabel := ascStateLabels[old]
				if oldLabel == "" {
					oldLabel = old
				}
				lines = append(lines, fmt.Sprintf("原状态：%s (%s)", oldLabel, old))
			}
			if ts := envelope.Data.Attributes.Timestamp; ts != "" {
				lines = append(lines, "事件时间："+ts)
			}
			lines = append(lines,
				"记录编号："+inst.ID,
				"通知编号："+eventID,
				fmt.Sprintf("后台：https://appstoreconnect.apple.com/apps/%s/distribution", appID),
			)
			content = strings.Join(lines, "\n")
			data["instance_id"] = inst.ID
			data["state"] = state
		}

		event := ENotificationEvent{
			Source:    "app_store_connect",
			Scope:     appID,
			EventID:   eventID,
			EventType: eventType,
			Content:   content,
			Data:      data,
		}
		accepted, err := sink(c.Request.Context(), event)
		if err != nil {
			c.JSON(http.StatusBadGateway, gin.H{"detail": "Notification delivery failed"})
			return
		}
		c.JSON(http.StatusOK, gin.H{"received": true, "duplicate": !accepted})
	})
	return nil
}

func registerAppleV2Webhook(router gin.IRoutes, cfg EAppleNotificationsConfig, sink EventSink) error {
	if sink == nil {
		return errors.New("notify: apple notifications sink must not be nil")
	}
	if len(cfg.Apps) == 0 {
		return errors.New("notify: apple notifications require at least one app")
	}
	path := cfg.Path
	if path == "" {
		path = defaultAppleWebhookPath
	}

	verifiers := make(map[string]*EAppleNotificationVerifier, len(cfg.Apps))
	for appID, appCfg := range cfg.Apps {
		v, err := NewAppleNotificationVerifier(appCfg)
		if err != nil {
			return fmt.Errorf("notify: app %q verifier init failed: %w", appID, err)
		}
		verifiers[appID] = v
	}

	var selectedEvents map[string]struct{}
	if cfg.Events != nil {
		selectedEvents = make(map[string]struct{}, len(cfg.Events))
		for _, ev := range cfg.Events {
			selectedEvents[ev] = struct{}{}
		}
	}

	router.POST(path, func(c *gin.Context) {
		appID := c.Param("app_id")
		appCfg, ok := cfg.Apps[appID]
		verifier := verifiers[appID]
		if !ok || verifier == nil {
			c.JSON(http.StatusNotFound, gin.H{"detail": "Webhook is not configured"})
			return
		}

		raw, tooLarge, err := readBoundedBody(c.Request.Body, appleMaxBodyBytes)
		if tooLarge {
			c.JSON(http.StatusRequestEntityTooLarge, gin.H{"detail": "Webhook payload is too large"})
			return
		}
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid Apple notification"})
			return
		}

		var body struct {
			SignedPayload string `json:"signedPayload"`
		}
		if err := json.Unmarshal(raw, &body); err != nil || body.SignedPayload == "" || len(body.SignedPayload) > appleMaxSignedPayloadBytes {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid Apple notification"})
			return
		}

		verified, err := verifier.Verify(body.SignedPayload)
		if err != nil {
			c.JSON(http.StatusUnauthorized, gin.H{"detail": "Apple notification verification failed"})
			return
		}

		if selectedEvents != nil {
			if _, allowed := selectedEvents[verified.NotificationType]; !allowed {
				c.JSON(http.StatusOK, gin.H{"received": true, "ignored": true})
				return
			}
		}

		appName := appCfg.Name
		if appName == "" {
			appName = "Apple"
		}
		lines := []string{
			"Apple 通知 · " + verified.NotificationType,
			"应用：" + appName,
			"环境：" + verified.Environment,
			"Bundle ID：" + verified.BundleID,
		}
		if verified.Subtype != "" {
			lines = append(lines, "子类型："+verified.Subtype)
		}
		if verified.ProductID != "" {
			lines = append(lines, "商品："+verified.ProductID)
		}
		if verified.TransactionID != "" {
			lines = append(lines, "交易号："+verified.TransactionID)
		}
		lines = append(lines, "通知编号："+verified.NotificationID)

		data := map[string]any{
			"notification_id":   verified.NotificationID,
			"bundle_id":         verified.BundleID,
			"environment":       verified.Environment,
			"notification_type": verified.NotificationType,
		}
		if verified.Subtype != "" {
			data["subtype"] = verified.Subtype
		}
		if verified.ProductID != "" {
			data["product_id"] = verified.ProductID
		}
		if verified.TransactionID != "" {
			data["transaction_id"] = verified.TransactionID
		}

		event := ENotificationEvent{
			Source:    "apple_notifications",
			Scope:     appID,
			EventID:   verified.NotificationID,
			EventType: verified.NotificationType,
			Content:   strings.Join(lines, "\n"),
			Data:      data,
		}
		accepted, err := sink(c.Request.Context(), event)
		if err != nil {
			c.JSON(http.StatusBadGateway, gin.H{"detail": "Notification delivery failed"})
			return
		}
		c.JSON(http.StatusOK, gin.H{"received": true, "duplicate": !accepted})
	})
	return nil
}

func verifyASCSignature(secret, header string, body []byte) bool {
	if secret == "" || !strings.HasPrefix(header, "hmacsha256=") {
		return false
	}
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write(body)
	expected := "hmacsha256=" + hex.EncodeToString(mac.Sum(nil))
	return hmac.Equal([]byte(header), []byte(expected))
}
