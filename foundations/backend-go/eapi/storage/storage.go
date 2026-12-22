package storage

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"
	"unicode"

	"github.com/aws/aws-sdk-go-v2/aws"
	awshttp "github.com/aws/aws-sdk-go-v2/aws/transport/http"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"
	"github.com/aws/smithy-go"
	"github.com/aws/smithy-go/middleware"
	smithyhttp "github.com/aws/smithy-go/transport/http"
)

const (
	// AddressingStyleAuto 由 SDK 自动选择寻址样式（默认）。
	AddressingStyleAuto = "auto"
	// AddressingStylePath 使用路径式寻址（https://endpoint/bucket/key）。
	AddressingStylePath = "path"
	// AddressingStyleVirtual 使用虚拟主机式寻址（https://bucket.endpoint/key）。
	AddressingStyleVirtual = "virtual"

	// ChecksumModeWhenSupported 在操作支持时启用 SDK 默认校验（默认）。
	ChecksumModeWhenSupported = "when_supported"
	// ChecksumModeWhenRequired 仅在服务端强制要求时启用校验（用于兼容特定网关）。
	ChecksumModeWhenRequired = "when_required"

	maxKeyUTF8Bytes = 1024
	maxPresignTTL   = 3600 * time.Second
)

var (
	// ErrObjectNotFound 表示服务端明确报告对象不存在，或对读取请求返回无具体错误码的 404。
	ErrObjectNotFound = errors.New("storage: object not found")
	// ErrAccessDenied 表示服务端拒绝访问；无列举权限时缺失对象也可能返回 403。
	ErrAccessDenied = errors.New("storage: access denied")
)

// ES3Config 定义单个 S3 存储桶的接入配置。
// EndpointURL 须为完整的 HTTP(S) 服务地址；AddressingStyle 与 ChecksumMode 为空时分别默认 auto 与 when_supported。
type ES3Config struct {
	EndpointURL     string
	Region          string
	Bucket          string
	AccessKey       string
	SecretKey       string
	AddressingStyle string
	ChecksumMode    string
}

// Validate 校验 S3 配置合法性，禁止在 EndpointURL 中嵌入凭据、查询参数或片段。
func (c ES3Config) Validate() error {
	if hasWhitespace(c.EndpointURL) {
		return errors.New("storage: endpoint_url must be a valid HTTP(S) URL without credentials, query, or fragment")
	}
	parsed, err := url.Parse(c.EndpointURL)
	if err != nil {
		return errors.New("storage: endpoint_url must be a valid HTTP(S) URL")
	}
	if parsed.Scheme != "http" && parsed.Scheme != "https" {
		return errors.New("storage: endpoint_url must be a valid HTTP(S) URL without credentials, query, or fragment")
	}
	if parsed.Hostname() == "" || parsed.User != nil || parsed.RawQuery != "" || parsed.ForceQuery || parsed.Fragment != "" {
		return errors.New("storage: endpoint_url must be a valid HTTP(S) URL without credentials, query, or fragment")
	}
	if portStr := parsed.Port(); portStr != "" {
		port, err := strconv.Atoi(portStr)
		if err != nil || port <= 0 || port > 65535 {
			return errors.New("storage: endpoint_url must have a valid port")
		}
	}

	required := []struct {
		name  string
		value string
	}{
		{"region", c.Region},
		{"bucket", c.Bucket},
		{"access_key", c.AccessKey},
		{"secret_key", c.SecretKey},
	}
	for _, f := range required {
		if f.value == "" || hasWhitespace(f.value) {
			return fmt.Errorf("storage: %s must not be empty or contain whitespace", f.name)
		}
	}

	switch c.effectiveAddressingStyle() {
	case AddressingStyleAuto, AddressingStylePath, AddressingStyleVirtual:
	default:
		return fmt.Errorf("storage: unsupported addressing_style %q", c.AddressingStyle)
	}

	switch c.effectiveChecksumMode() {
	case ChecksumModeWhenSupported, ChecksumModeWhenRequired:
	default:
		return fmt.Errorf("storage: unsupported checksum_mode %q", c.ChecksumMode)
	}

	return nil
}

func (c ES3Config) effectiveAddressingStyle() string {
	if c.AddressingStyle == "" {
		return AddressingStyleAuto
	}
	return c.AddressingStyle
}

func (c ES3Config) effectiveChecksumMode() string {
	if c.ChecksumMode == "" {
		return ChecksumModeWhenSupported
	}
	return c.ChecksumMode
}

// EObjectInfo 表示对象的键、字节数及元数据。ETag 为不透明值，列表接口不返回 ContentType。
type EObjectInfo struct {
	Key         string
	SizeBytes   int64
	ETag        string
	ContentType string
}

// ESignedLink 表示短期下载预签名链接。
// 仅向调用方暴露 QID、ExpiresAt 与 URL；SignatureHash 供内部对账核验。
// String() 隐去 URL 与 SignatureHash，防止日志误泄露签名信息。
type ESignedLink struct {
	QID           string
	ExpiresAt     time.Time
	URL           string
	SignatureHash string
}

// String 返回脱敏后的描述，不输出 URL 与 SignatureHash。
func (l ESignedLink) String() string {
	return fmt.Sprintf("ESignedLink{QID:%q, ExpiresAt:%s}", l.QID, l.ExpiresAt.UTC().Format(time.RFC3339))
}

// EStorageError 封装 S3 操作失败时的操作名、服务端错误码、状态码与请求标识。
// 支持 errors.Is(err, ErrObjectNotFound) 与 errors.Is(err, ErrAccessDenied)。
type EStorageError struct {
	Operation  string
	Code       string
	StatusCode int
	RequestID  string
	Err        error
}

func (e *EStorageError) Error() string {
	if e.Code != "" {
		return fmt.Sprintf("S3 %s 失败(%s)", e.Operation, e.Code)
	}
	return fmt.Sprintf("S3 %s 失败", e.Operation)
}

func (e *EStorageError) Unwrap() error {
	return e.Err
}

// S3Option 定义构造 ES3Storage 时的可选配置。
type S3Option func(*s3BuildOptions)

type s3BuildOptions struct {
	httpClient s3.HTTPClient
}

// WithHTTPClient 注入自定义 HTTP 客户端（如测试用的 httptest.Server 客户端或自定义超时/代理传输层）。
func WithHTTPClient(client s3.HTTPClient) S3Option {
	return func(o *s3BuildOptions) {
		o.httpClient = client
	}
}

// ES3Storage 封装绑定到单一存储桶的 S3 对象操作，并发安全，建议进程内复用同一实例。
type ES3Storage struct {
	cfg     ES3Config
	client  *s3.Client
	presign *s3.PresignClient
}

// NewS3Storage 校验配置并创建绑定到 cfg.Bucket 的 S3 客户端。
func NewS3Storage(cfg ES3Config, opts ...S3Option) (*ES3Storage, error) {
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	cfg.AddressingStyle = cfg.effectiveAddressingStyle()
	cfg.ChecksumMode = cfg.effectiveChecksumMode()

	var buildOpts s3BuildOptions
	for _, opt := range opts {
		if opt != nil {
			opt(&buildOpts)
		}
	}

	reqChecksum := aws.RequestChecksumCalculationWhenSupported
	respChecksum := aws.ResponseChecksumValidationWhenSupported
	if cfg.ChecksumMode == ChecksumModeWhenRequired {
		reqChecksum = aws.RequestChecksumCalculationWhenRequired
		respChecksum = aws.ResponseChecksumValidationWhenRequired
	}

	clientOpts := s3.Options{
		Region:                     cfg.Region,
		BaseEndpoint:               aws.String(cfg.EndpointURL),
		Credentials:                credentials.NewStaticCredentialsProvider(cfg.AccessKey, cfg.SecretKey, ""),
		UsePathStyle:               cfg.AddressingStyle == AddressingStylePath,
		RequestChecksumCalculation: reqChecksum,
		ResponseChecksumValidation: respChecksum,
		HTTPClient:                 buildOpts.httpClient,
	}

	client := s3.New(clientOpts)
	return &ES3Storage{
		cfg:     cfg,
		client:  client,
		presign: s3.NewPresignClient(client),
	}, nil
}

// Bucket 返回本实例绑定的唯一存储桶标识，供日志与签名共享。
func (s *ES3Storage) Bucket() string {
	return s.cfg.Bucket
}

// UploadFile 将本地文件上传到指定对象键。
// key 须为 1..1024 个 UTF-8 字节；重复 key 沿用存储桶的覆盖及版本策略。
func (s *ES3Storage) UploadFile(ctx context.Context, key, sourcePath, contentType string) error {
	if err := validateKey(key, false); err != nil {
		return err
	}
	file, err := os.Open(sourcePath)
	if err != nil {
		return err
	}
	defer file.Close()

	input := &s3.PutObjectInput{
		Bucket: aws.String(s.cfg.Bucket),
		Key:    aws.String(key),
		Body:   file,
	}
	if contentType != "" {
		input.ContentType = aws.String(contentType)
	}
	if _, err := s.client.PutObject(ctx, input); err != nil {
		return mapS3Error("upload_file", err)
	}
	return nil
}

// DownloadFile 下载对象到本地 destPath，目标父目录须已存在。
// 先写入同目录临时文件并在传输与落盘成功后原子重命名替换目标，失败时清理临时文件。
func (s *ES3Storage) DownloadFile(ctx context.Context, key, destPath string) error {
	if err := validateKey(key, false); err != nil {
		return err
	}
	dir := filepath.Dir(destPath)
	tmpFile, err := os.CreateTemp(dir, ".eapi-s3-download-*")
	if err != nil {
		return err
	}
	tmpPath := tmpFile.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = tmpFile.Close()
			_ = os.Remove(tmpPath)
		}
	}()

	out, err := s.client.GetObject(ctx, &s3.GetObjectInput{
		Bucket: aws.String(s.cfg.Bucket),
		Key:    aws.String(key),
	})
	if err != nil {
		return mapS3Error("download_file", err)
	}
	defer out.Body.Close()

	if _, err := io.Copy(tmpFile, out.Body); err != nil {
		return mapS3Error("download_file", err)
	}
	if err := tmpFile.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpPath, destPath); err != nil {
		return err
	}
	cleanup = false
	return nil
}

// PresignDownload 生成路径式 HTTPS GET SigV4 预签名链接，签名覆盖 qid 查询参数，允许客户端自行分段。
// 要求配置为 path 寻址且 EndpointURL 为无子路径的 HTTPS 端点，1s <= ttl <= 3600s。
func (s *ES3Storage) PresignDownload(ctx context.Context, key, qid string, ttl time.Duration) (ESignedLink, error) {
	endpoint, err := url.Parse(s.cfg.EndpointURL)
	if err != nil {
		return ESignedLink{}, errors.New("storage: invalid endpoint_url")
	}
	if s.cfg.AddressingStyle != AddressingStylePath || endpoint.Scheme != "https" || (endpoint.Path != "" && endpoint.Path != "/") {
		return ESignedLink{}, errors.New("storage: download presign requires HTTPS endpoint without sub-path and path addressing_style")
	}
	if err := validateKey(key, false); err != nil {
		return ESignedLink{}, err
	}
	if strings.Contains(s.cfg.Bucket, "/") {
		return ESignedLink{}, errors.New("storage: invalid download path")
	}
	for _, seg := range strings.Split(key, "/") {
		if seg == "" || seg == "." || seg == ".." {
			return ESignedLink{}, errors.New("storage: invalid download path")
		}
	}
	if qid == "" || ttl < time.Second || ttl > maxPresignTTL || ttl%time.Second != 0 {
		return ESignedLink{}, errors.New("storage: invalid qid or ttl (must be whole seconds in 1s..3600s)")
	}

	presigned, err := s.presign.PresignGetObject(
		ctx,
		&s3.GetObjectInput{
			Bucket: aws.String(s.cfg.Bucket),
			Key:    aws.String(key),
		},
		s3.WithPresignExpires(ttl),
		func(po *s3.PresignOptions) {
			po.ClientOptions = append(po.ClientOptions, func(o *s3.Options) {
				o.APIOptions = append(o.APIOptions, addQueryParamMiddleware("qid", qid))
			})
		},
	)
	if err != nil {
		return ESignedLink{}, mapS3Error("presign_download", err)
	}

	parsed, err := url.Parse(presigned.URL)
	if err != nil {
		return ESignedLink{}, &EStorageError{Operation: "presign_download", Code: "InvalidResponse", Err: err}
	}
	query := parsed.Query()
	amzDate := query.Get("X-Amz-Date")
	amzSig := query.Get("X-Amz-Signature")
	if amzDate == "" || amzSig == "" {
		return ESignedLink{}, &EStorageError{Operation: "presign_download", Code: "InvalidResponse"}
	}
	issued, err := time.Parse("20060102T150405Z", amzDate)
	if err != nil {
		return ESignedLink{}, &EStorageError{Operation: "presign_download", Code: "InvalidResponse", Err: err}
	}
	sum := sha256.Sum256([]byte(amzSig))
	return ESignedLink{
		QID:           qid,
		ExpiresAt:     issued.UTC().Add(ttl),
		URL:           presigned.URL,
		SignatureHash: hex.EncodeToString(sum[:]),
	}, nil
}

// Stat 通过 HeadObject 查询对象元数据，区分 403 与 404 错误。
func (s *ES3Storage) Stat(ctx context.Context, key string) (EObjectInfo, error) {
	if err := validateKey(key, false); err != nil {
		return EObjectInfo{}, err
	}
	out, err := s.client.HeadObject(ctx, &s3.HeadObjectInput{
		Bucket: aws.String(s.cfg.Bucket),
		Key:    aws.String(key),
	})
	if err != nil {
		return EObjectInfo{}, mapS3Error("stat", err)
	}
	size, err := objectSize(out.ContentLength, "stat")
	if err != nil {
		return EObjectInfo{}, err
	}
	return EObjectInfo{
		Key:         key,
		SizeBytes:   size,
		ETag:        aws.ToString(out.ETag),
		ContentType: aws.ToString(out.ContentType),
	}, nil
}

// ListObjects 按前缀自动翻页列举全部匹配对象。prefix 可为空字符串以列举整桶。
func (s *ES3Storage) ListObjects(ctx context.Context, prefix string) ([]EObjectInfo, error) {
	var items []EObjectInfo
	err := s.ListObjectsIter(ctx, prefix, func(info EObjectInfo) error {
		items = append(items, info)
		return nil
	})
	if err != nil {
		return nil, err
	}
	return items, nil
}

// ListObjectsIter 按前缀流式翻页列举对象，适合大桶遍历。
// fn 返回非 nil 错误时立即终止迭代并原样返回该错误。
func (s *ES3Storage) ListObjectsIter(ctx context.Context, prefix string, fn func(EObjectInfo) error) error {
	if err := validateKey(prefix, true); err != nil {
		return err
	}
	if fn == nil {
		return errors.New("storage: callback must not be nil")
	}

	input := &s3.ListObjectsV2Input{
		Bucket: aws.String(s.cfg.Bucket),
	}
	if prefix != "" {
		input.Prefix = aws.String(prefix)
	}
	paginator := s3.NewListObjectsV2Paginator(s.client, input)
	for paginator.HasMorePages() {
		page, err := paginator.NextPage(ctx)
		if err != nil {
			return mapS3Error("list_objects", err)
		}
		for _, item := range page.Contents {
			key := aws.ToString(item.Key)
			if key == "" {
				return &EStorageError{Operation: "list_objects", Code: "InvalidResponse"}
			}
			size, err := objectSize(item.Size, "list_objects")
			if err != nil {
				return err
			}
			if err := fn(EObjectInfo{
				Key:       key,
				SizeBytes: size,
				ETag:      aws.ToString(item.ETag),
			}); err != nil {
				return err
			}
		}
	}
	return nil
}

// addQueryParamMiddleware 在 SigV4 签名前向请求注入查询参数，确保参数纳入规范查询串并受签名保护。
func addQueryParamMiddleware(name, value string) func(*middleware.Stack) error {
	return func(stack *middleware.Stack) error {
		return stack.Build.Add(middleware.BuildMiddlewareFunc(
			"eapi-storage-add-query-"+name,
			func(ctx context.Context, in middleware.BuildInput, next middleware.BuildHandler) (middleware.BuildOutput, middleware.Metadata, error) {
				req, ok := in.Request.(*smithyhttp.Request)
				if !ok {
					return next.HandleBuild(ctx, in)
				}
				q := req.URL.Query()
				q.Set(name, value)
				req.URL.RawQuery = q.Encode()
				return next.HandleBuild(ctx, in)
			},
		), middleware.After)
	}
}

func validateKey(value string, allowEmpty bool) error {
	if (value == "" && !allowEmpty) || len(value) > maxKeyUTF8Bytes {
		return errors.New("storage: key must be 1-1024 UTF-8 bytes (prefix may be empty)")
	}
	return nil
}

func objectSize(size *int64, operation string) (int64, error) {
	if size == nil || *size < 0 {
		return 0, &EStorageError{Operation: operation, Code: "InvalidResponse"}
	}
	return *size, nil
}

func mapS3Error(operation string, err error) error {
	var apiErr smithy.APIError
	var awsRespErr *awshttp.ResponseError
	var smithyRespErr *smithyhttp.ResponseError

	var code string
	var statusCode int
	var requestID string

	if errors.As(err, &apiErr) {
		code = apiErr.ErrorCode()
	}
	if errors.As(err, &awsRespErr) {
		requestID = awsRespErr.ServiceRequestID()
		statusCode = awsRespErr.HTTPStatusCode()
	} else if errors.As(err, &smithyRespErr) {
		statusCode = smithyRespErr.HTTPStatusCode()
		if resp := smithyRespErr.HTTPResponse(); resp != nil {
			requestID = resp.Header.Get("X-Amz-Request-Id")
		}
	}

	sentinel := err
	if statusCode == http.StatusForbidden || code == "403" || code == "AccessDenied" {
		sentinel = ErrAccessDenied
	} else if (operation == "stat" || operation == "download_file") &&
		((statusCode == http.StatusNotFound && code == "") || code == "NoSuchKey" || code == "NotFound" || code == "404") {
		sentinel = ErrObjectNotFound
	}

	return &EStorageError{
		Operation:  operation,
		Code:       code,
		StatusCode: statusCode,
		RequestID:  requestID,
		Err:        sentinel,
	}
}

func hasWhitespace(s string) bool {
	for _, r := range s {
		if unicode.IsSpace(r) {
			return true
		}
	}
	return false
}
