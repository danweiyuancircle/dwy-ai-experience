package storage

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"
)

func TestES3ConfigValidate(t *testing.T) {
	valid := ES3Config{
		EndpointURL: "https://s3.example.org:9000",
		Region:      "us-east-1",
		Bucket:      "assets",
		AccessKey:   "ak",
		SecretKey:   "sk",
	}
	if err := valid.Validate(); err != nil {
		t.Fatalf("expected valid config, got %v", err)
	}

	cases := []struct {
		name   string
		mutate func(*ES3Config)
	}{
		{"invalid_scheme", func(c *ES3Config) { c.EndpointURL = "ftp://s3.example.org" }},
		{"missing_host", func(c *ES3Config) { c.EndpointURL = "https://" }},
		{"userinfo", func(c *ES3Config) { c.EndpointURL = "https://user:pass@s3.example.org" }},
		{"query", func(c *ES3Config) { c.EndpointURL = "https://s3.example.org?x=1" }},
		{"empty_query_mark", func(c *ES3Config) { c.EndpointURL = "https://s3.example.org?" }},
		{"fragment", func(c *ES3Config) { c.EndpointURL = "https://s3.example.org#frag" }},
		{"port_zero", func(c *ES3Config) { c.EndpointURL = "https://s3.example.org:0" }},
		{"whitespace_endpoint", func(c *ES3Config) { c.EndpointURL = "https://s3.example.org/ a" }},
		{"empty_region", func(c *ES3Config) { c.Region = "" }},
		{"whitespace_bucket", func(c *ES3Config) { c.Bucket = "my bucket" }},
		{"empty_access_key", func(c *ES3Config) { c.AccessKey = "" }},
		{"whitespace_secret_key", func(c *ES3Config) { c.SecretKey = "sk\t" }},
		{"bad_addressing_style", func(c *ES3Config) { c.AddressingStyle = "subdomain" }},
		{"bad_checksum_mode", func(c *ES3Config) { c.ChecksumMode = "always" }},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			cfg := valid
			tc.mutate(&cfg)
			if err := cfg.Validate(); err == nil {
				t.Fatalf("expected error for %s", tc.name)
			}
		})
	}
}

func TestPresignDownload(t *testing.T) {
	cfg := ES3Config{
		EndpointURL:     "https://example.org",
		Region:          "test",
		Bucket:          "private",
		AccessKey:       "test-ak",
		SecretKey:       "test-sk",
		AddressingStyle: AddressingStylePath,
	}
	store, err := NewS3Storage(cfg)
	if err != nil {
		t.Fatalf("NewS3Storage: %v", err)
	}

	qid := strings.Repeat("a", 32)
	link, err := store.PresignDownload(context.Background(), "a/test file", qid, 65*time.Second)
	if err != nil {
		t.Fatalf("PresignDownload: %v", err)
	}

	parsed, err := url.Parse(link.URL)
	if err != nil {
		t.Fatalf("parse url: %v", err)
	}
	if parsed.EscapedPath() != "/private/a/test%20file" {
		t.Fatalf("unexpected path: got %q, want %q", parsed.EscapedPath(), "/private/a/test%20file")
	}

	q := parsed.Query()
	if got := q.Get("X-Amz-Expires"); got != "65" {
		t.Fatalf("X-Amz-Expires: got %q, want 65", got)
	}
	if got := q.Get("qid"); got != qid {
		t.Fatalf("qid: got %q, want %q", got, qid)
	}
	sig := q.Get("X-Amz-Signature")
	if sig == "" {
		t.Fatal("missing X-Amz-Signature")
	}
	expectedSum := sha256.Sum256([]byte(sig))
	if link.SignatureHash != hex.EncodeToString(expectedSum[:]) || len(link.SignatureHash) != 64 {
		t.Fatalf("unexpected signature hash: %q", link.SignatureHash)
	}

	issued, err := time.Parse("20060102T150405Z", q.Get("X-Amz-Date"))
	if err != nil {
		t.Fatalf("parse X-Amz-Date: %v", err)
	}
	if !link.ExpiresAt.Equal(issued.Add(65 * time.Second)) {
		t.Fatalf("ExpiresAt mismatch: got %v, want %v", link.ExpiresAt, issued.Add(65*time.Second))
	}

	// 验证不同 qid 会产生不同 SigV4 签名，确认 qid 已参与签名计算。
	otherLink, err := store.PresignDownload(context.Background(), "a/test file", strings.Repeat("b", 32), 65*time.Second)
	if err != nil {
		t.Fatalf("PresignDownload second: %v", err)
	}
	if otherLink.SignatureHash == link.SignatureHash {
		t.Fatal("expected different signature hash for different qid")
	}

	// String() 必须脱敏，不得泄露 URL 或 SignatureHash。
	str := link.String()
	if strings.Contains(str, link.URL) || strings.Contains(str, link.SignatureHash) || strings.Contains(str, sig) {
		t.Fatalf("ESignedLink.String() leaked secret: %s", str)
	}

	// 非法路径 / 参数校验
	badCases := []struct {
		name string
		key  string
		qid  string
		ttl  time.Duration
	}{
		{"dotdot", "a/../secret", qid, 65 * time.Second},
		{"dot", "a/./file", qid, 65 * time.Second},
		{"empty_segment", "a//file", qid, 65 * time.Second},
		{"leading_slash", "/a/file", qid, 65 * time.Second},
		{"empty_qid", "a/file", "", 65 * time.Second},
		{"zero_ttl", "a/file", qid, 0},
		{"too_long_ttl", "a/file", qid, 3601 * time.Second},
		{"subsecond_ttl", "a/file", qid, 1500 * time.Millisecond},
	}
	for _, tc := range badCases {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := store.PresignDownload(context.Background(), tc.key, tc.qid, tc.ttl); err == nil {
				t.Fatalf("expected error for %s", tc.name)
			}
		})
	}

	// 非 path 或非 HTTPS 或带子路径端点拒绝预签名
	invalidConfigs := []ES3Config{
		{EndpointURL: "http://example.org", Region: "test", Bucket: "private", AccessKey: "ak", SecretKey: "sk", AddressingStyle: AddressingStylePath},
		{EndpointURL: "https://example.org/prefix", Region: "test", Bucket: "private", AccessKey: "ak", SecretKey: "sk", AddressingStyle: AddressingStylePath},
		{EndpointURL: "https://example.org", Region: "test", Bucket: "private", AccessKey: "ak", SecretKey: "sk", AddressingStyle: AddressingStyleAuto},
		{EndpointURL: "https://example.org", Region: "test", Bucket: "a/b", AccessKey: "ak", SecretKey: "sk", AddressingStyle: AddressingStylePath},
	}
	for i, badCfg := range invalidConfigs {
		s, err := NewS3Storage(badCfg)
		if err != nil {
			t.Fatalf("config %d unexpected validate error: %v", i, err)
		}
		if _, err := s.PresignDownload(context.Background(), "a/file", qid, 60*time.Second); err == nil {
			t.Fatalf("config %d expected presign error", i)
		}
	}
}

type mockObject struct {
	data        []byte
	contentType string
	etag        string
}

func newFakeS3Server(t *testing.T) (*httptest.Server, *sync.Mutex, map[string]mockObject) {
	t.Helper()
	var mu sync.Mutex
	objects := make(map[string]mockObject)

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Amz-Request-Id", "req-test-123")
		path := strings.TrimPrefix(r.URL.Path, "/")
		bucket, key, _ := strings.Cut(path, "/")

		if bucket != "test-bucket" {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`<Error><Code>NoSuchBucket</Code><Message>bucket not found</Message></Error>`))
			return
		}

		// ListObjectsV2
		if r.Method == http.MethodGet && key == "" && r.URL.Query().Get("list-type") == "2" {
			prefix := r.URL.Query().Get("prefix")
			token := r.URL.Query().Get("continuation-token")
			mu.Lock()
			var matched []string
			for k := range objects {
				if strings.HasPrefix(k, prefix) {
					matched = append(matched, k)
				}
			}
			// 按字典序排序
			for i := 0; i < len(matched); i++ {
				for j := i + 1; j < len(matched); j++ {
					if matched[j] < matched[i] {
						matched[i], matched[j] = matched[j], matched[i]
					}
				}
			}

			// 每页最多返回 2 个对象以验证自动翻页
			start := 0
			if token == "page2" {
				start = 2
			}
			end := start + 2
			truncated := false
			nextToken := ""
			if end < len(matched) {
				truncated = true
				nextToken = "page2"
			} else {
				end = len(matched)
			}

			var sb strings.Builder
			sb.WriteString(`<?xml version="1.0" encoding="UTF-8"?>`)
			sb.WriteString(`<ListBucketResult xmlns="http://s3.amazonaws.com/doc/2006-03-01/">`)
			fmt.Fprintf(&sb, `<Name>%s</Name><Prefix>%s</Prefix><KeyCount>%d</KeyCount><IsTruncated>%t</IsTruncated>`,
				bucket, prefix, end-start, truncated)
			if nextToken != "" {
				fmt.Fprintf(&sb, `<NextContinuationToken>%s</NextContinuationToken>`, nextToken)
			}
			for _, k := range matched[start:end] {
				obj := objects[k]
				fmt.Fprintf(&sb, `<Contents><Key>%s</Key><Size>%d</Size><ETag>%s</ETag></Contents>`,
					k, len(obj.data), obj.etag)
			}
			sb.WriteString(`</ListBucketResult>`)
			mu.Unlock()

			w.Header().Set("Content-Type", "application/xml")
			w.WriteHeader(http.StatusOK)
			_, _ = w.Write([]byte(sb.String()))
			return
		}

		// 特殊 key 用于模拟 403 / NoSuchBucket / 服务端错误
		if bucket == "missing-bucket" {
			w.Header().Set("Content-Type", "application/xml")
			w.WriteHeader(http.StatusNotFound)
			if r.Method != http.MethodHead {
				_, _ = w.Write([]byte(`<Error><Code>NoSuchBucket</Code><Message>The specified bucket does not exist.</Message></Error>`))
			}
			return
		}
		if key == "forbidden.bin" {
			w.Header().Set("Content-Type", "application/xml")
			w.WriteHeader(http.StatusForbidden)
			if r.Method != http.MethodHead {
				_, _ = w.Write([]byte(`<Error><Code>AccessDenied</Code><Message>Access Denied</Message></Error>`))
			}
			return
		}
		if key == "corrupt-stream.bin" && r.Method == http.MethodGet {
			w.Header().Set("Content-Length", "100")
			w.WriteHeader(http.StatusOK)
			_, _ = w.Write([]byte("partial"))
			return
		}

		switch r.Method {
		case http.MethodPut:
			body, err := io.ReadAll(r.Body)
			if err != nil {
				w.WriteHeader(http.StatusInternalServerError)
				return
			}
			sum := sha256.Sum256(body)
			etag := fmt.Sprintf(`"%s"`, hex.EncodeToString(sum[:8]))
			mu.Lock()
			objects[key] = mockObject{
				data:        body,
				contentType: r.Header.Get("Content-Type"),
				etag:        etag,
			}
			mu.Unlock()
			w.Header().Set("ETag", etag)
			w.WriteHeader(http.StatusOK)

		case http.MethodHead:
			mu.Lock()
			obj, ok := objects[key]
			mu.Unlock()
			if !ok {
				w.WriteHeader(http.StatusNotFound)
				return
			}
			w.Header().Set("Content-Length", fmt.Sprintf("%d", len(obj.data)))
			w.Header().Set("ETag", obj.etag)
			if obj.contentType != "" {
				w.Header().Set("Content-Type", obj.contentType)
			}
			w.WriteHeader(http.StatusOK)

		case http.MethodGet:
			mu.Lock()
			obj, ok := objects[key]
			mu.Unlock()
			if !ok {
				w.Header().Set("Content-Type", "application/xml")
				w.WriteHeader(http.StatusNotFound)
				_, _ = w.Write([]byte(`<Error><Code>NoSuchKey</Code><Message>The specified key does not exist.</Message></Error>`))
				return
			}
			w.Header().Set("Content-Length", fmt.Sprintf("%d", len(obj.data)))
			w.Header().Set("ETag", obj.etag)
			if obj.contentType != "" {
				w.Header().Set("Content-Type", obj.contentType)
			}
			w.WriteHeader(http.StatusOK)
			_, _ = w.Write(obj.data)

		default:
			w.WriteHeader(http.StatusMethodNotAllowed)
		}
	}))
	t.Cleanup(srv.Close)
	return srv, &mu, objects
}

func TestS3StorageOperationsAndErrors(t *testing.T) {
	srv, _, _ := newFakeS3Server(t)

	store, err := NewS3Storage(
		ES3Config{
			EndpointURL:     srv.URL,
			Region:          "us-east-1",
			Bucket:          "test-bucket",
			AccessKey:       "ak",
			SecretKey:       "sk",
			AddressingStyle: AddressingStylePath,
			ChecksumMode:    ChecksumModeWhenRequired,
		},
		WithHTTPClient(srv.Client()),
	)
	if err != nil {
		t.Fatalf("NewS3Storage: %v", err)
	}
	if store.Bucket() != "test-bucket" {
		t.Fatalf("Bucket() got %q", store.Bucket())
	}

	ctx := context.Background()
	tmpDir := t.TempDir()

	// 1. UploadFile + Stat + DownloadFile
	srcPath := filepath.Join(tmpDir, "src.txt")
	payload := []byte("hello s3 storage atomic download test")
	if err := os.WriteFile(srcPath, payload, 0o600); err != nil {
		t.Fatalf("write src: %v", err)
	}
	if err := store.UploadFile(ctx, "docs/hello.txt", srcPath, "text/plain"); err != nil {
		t.Fatalf("UploadFile: %v", err)
	}

	info, err := store.Stat(ctx, "docs/hello.txt")
	if err != nil {
		t.Fatalf("Stat: %v", err)
	}
	if info.Key != "docs/hello.txt" || info.SizeBytes != int64(len(payload)) || info.ContentType != "text/plain" || info.ETag == "" {
		t.Fatalf("unexpected Stat result: %+v", info)
	}

	// 目标已存在旧内容，验证 DownloadFile 原子替换成功
	destPath := filepath.Join(tmpDir, "dest.txt")
	if err := os.WriteFile(destPath, []byte("old-content"), 0o600); err != nil {
		t.Fatalf("write dest: %v", err)
	}
	if err := store.DownloadFile(ctx, "docs/hello.txt", destPath); err != nil {
		t.Fatalf("DownloadFile: %v", err)
	}
	got, err := os.ReadFile(destPath)
	if err != nil {
		t.Fatalf("read dest: %v", err)
	}
	if string(got) != string(payload) {
		t.Fatalf("downloaded content mismatch: got %q, want %q", got, payload)
	}

	// 2. DownloadFile 失败时不得覆盖已有文件且清理临时文件
	if err := store.DownloadFile(ctx, "docs/missing.txt", destPath); !errors.Is(err, ErrObjectNotFound) {
		t.Fatalf("expected ErrObjectNotFound on missing download, got %v", err)
	}
	gotAfterFail, _ := os.ReadFile(destPath)
	if string(gotAfterFail) != string(payload) {
		t.Fatalf("existing file mutated on failed download: %q", gotAfterFail)
	}
	entries, _ := os.ReadDir(tmpDir)
	for _, entry := range entries {
		if strings.HasPrefix(entry.Name(), ".eapi-s3-download-") {
			t.Fatalf("temp file leaked after failed download: %s", entry.Name())
		}
	}

	// 3. 404 与 403 错误映射与 EStorageError 元数据
	err = store.DownloadFile(ctx, "forbidden.bin", destPath)
	if !errors.Is(err, ErrAccessDenied) {
		t.Fatalf("expected ErrAccessDenied, got %v", err)
	}
	var storageErr *EStorageError
	if !errors.As(err, &storageErr) || storageErr.StatusCode != 403 || storageErr.RequestID != "req-test-123" || storageErr.Operation != "download_file" {
		t.Fatalf("unexpected EStorageError for 403: %+v", storageErr)
	}

	_, err = store.Stat(ctx, "docs/not-exist.txt")
	if !errors.Is(err, ErrObjectNotFound) {
		t.Fatalf("expected ErrObjectNotFound on Stat 404, got %v", err)
	}
	if !errors.As(err, &storageErr) || storageErr.StatusCode != 404 || storageErr.Operation != "stat" {
		t.Fatalf("unexpected EStorageError for Stat 404: %+v", storageErr)
	}

	_, err = store.Stat(ctx, "forbidden.bin")
	if !errors.Is(err, ErrAccessDenied) {
		t.Fatalf("expected ErrAccessDenied on Stat 403, got %v", err)
	}

	// 3b. NoSuchBucket(404) 不得误映射为 ErrObjectNotFound
	missingBucketStore, err := NewS3Storage(
		ES3Config{
			EndpointURL:     srv.URL,
			Region:          "us-east-1",
			Bucket:          "missing-bucket",
			AccessKey:       "ak",
			SecretKey:       "sk",
			AddressingStyle: AddressingStylePath,
			ChecksumMode:    ChecksumModeWhenRequired,
		},
		WithHTTPClient(srv.Client()),
	)
	if err != nil {
		t.Fatalf("NewS3Storage missing-bucket: %v", err)
	}
	err = missingBucketStore.DownloadFile(ctx, "docs/hello.txt", destPath)
	if errors.Is(err, ErrObjectNotFound) {
		t.Fatalf("NoSuchBucket must not be mapped to ErrObjectNotFound: %v", err)
	}
	if !errors.As(err, &storageErr) || storageErr.Code != "NoSuchBucket" || storageErr.StatusCode != 404 {
		t.Fatalf("unexpected EStorageError for NoSuchBucket: %+v (err=%v)", storageErr, err)
	}

	// 4. key 校验（空 key / 超 1024 字节）
	if err := store.UploadFile(ctx, "", srcPath, ""); err == nil {
		t.Fatal("expected error for empty key")
	}
	if err := store.UploadFile(ctx, strings.Repeat("k", 1025), srcPath, ""); err == nil {
		t.Fatal("expected error for >1024 byte key")
	}

	// 5. ListObjects 自动翻页与 ListObjectsIter 提前终止
	for _, k := range []string{"docs/a.txt", "docs/b.txt", "docs/c.txt", "other/x.txt"} {
		if err := store.UploadFile(ctx, k, srcPath, "text/plain"); err != nil {
			t.Fatalf("UploadFile %s: %v", k, err)
		}
	}
	items, err := store.ListObjects(ctx, "docs/")
	if err != nil {
		t.Fatalf("ListObjects: %v", err)
	}
	if len(items) != 4 {
		t.Fatalf("expected 4 items across pages, got %d: %+v", len(items), items)
	}

	stopErr := errors.New("stop early")
	var visited int
	err = store.ListObjectsIter(ctx, "", func(info EObjectInfo) error {
		visited++
		if visited == 2 {
			return stopErr
		}
		return nil
	})
	if !errors.Is(err, stopErr) || visited != 2 {
		t.Fatalf("ListObjectsIter early stop failed: err=%v visited=%d", err, visited)
	}
}
