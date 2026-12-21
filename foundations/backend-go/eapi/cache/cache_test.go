package cache

import (
	"context"
	"net"
	"strings"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
)

func TestOpen_EmptyConfig(t *testing.T) {
	ctx := context.Background()
	cases := []ECacheConfig{
		{},
		{URL: "   ", Addr: "\t"},
	}

	for _, cfg := range cases {
		c, err := Open(ctx, cfg)
		if err == nil {
			_ = c.Close()
			t.Fatalf("expected error for empty config %+v, got nil", cfg)
		}
	}
}

func TestOpen_InvalidURL(t *testing.T) {
	ctx := context.Background()
	cases := []struct {
		name   string
		url    string
		secret string
	}{
		{
			name:   "unsupported scheme",
			url:    "http://user:topsecret@localhost:6379/0",
			secret: "topsecret",
		},
		{
			name:   "invalid db index",
			url:    "redis://:secretpass@localhost:6379/notanumber",
			secret: "secretpass",
		},
		{
			name:   "malformed url syntax",
			url:    "redis://user:supersecret@localhost:6379/%zz",
			secret: "supersecret",
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			c, err := Open(ctx, ECacheConfig{URL: tc.url})
			if err == nil {
				_ = c.Close()
				t.Fatalf("expected error for invalid URL, got nil")
			}
			if strings.Contains(err.Error(), tc.secret) {
				t.Fatalf("error message leaked password: %v", err)
			}
		})
	}
}

func TestOpen_UnreachableAddr(t *testing.T) {
	// 占用临时端口后立即关闭，确保地址不可达。
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("net.Listen failed: %v", err)
	}
	addr := ln.Addr().String()
	_ = ln.Close()

	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()

	c, err := Open(ctx, ECacheConfig{
		Addr:        addr,
		DialTimeout: 100 * time.Millisecond,
	})
	if err == nil {
		_ = c.Close()
		t.Fatalf("expected error for unreachable addr %s, got nil", addr)
	}
}

func TestOpen_WithAddr_Miniredis(t *testing.T) {
	mr := miniredis.RunT(t)
	ctx := context.Background()

	c, err := Open(ctx, ECacheConfig{
		Addr:         mr.Addr(),
		DB:           1,
		PoolSize:     12,
		DialTimeout:  2 * time.Second,
		ReadTimeout:  time.Second,
		WriteTimeout: time.Second,
	})
	if err != nil {
		t.Fatalf("Open(Addr) failed: %v", err)
	}

	opts := c.Client().Options()
	if opts.PoolSize != 12 {
		t.Fatalf("PoolSize = %d, want 12", opts.PoolSize)
	}
	if opts.DialTimeout != 2*time.Second || opts.ReadTimeout != time.Second || opts.WriteTimeout != time.Second {
		t.Fatalf("unexpected timeouts: dial=%v read=%v write=%v", opts.DialTimeout, opts.ReadTimeout, opts.WriteTimeout)
	}
	if opts.DB != 1 {
		t.Fatalf("DB = %d, want 1", opts.DB)
	}

	if err := c.Ping(ctx); err != nil {
		t.Fatalf("Ping failed: %v", err)
	}

	if err := c.Client().Set(ctx, "greeting", "hello-dwy", time.Minute).Err(); err != nil {
		t.Fatalf("Set failed: %v", err)
	}
	got, err := c.Client().Get(ctx, "greeting").Result()
	if err != nil {
		t.Fatalf("Get failed: %v", err)
	}
	if got != "hello-dwy" {
		t.Fatalf("Get = %q, want %q", got, "hello-dwy")
	}

	if err := c.Close(); err != nil {
		t.Fatalf("Close failed: %v", err)
	}
	if err := c.Ping(ctx); err == nil {
		t.Fatalf("expected Ping after Close to fail")
	}
}

func TestOpen_WithURL_Miniredis(t *testing.T) {
	mr := miniredis.RunT(t)
	mr.RequireAuth("cache-secret")
	ctx := context.Background()

	// 同时提供 URL 和不可达 Addr，验证 URL 优先于 Addr。
	c, err := Open(ctx, ECacheConfig{
		URL:  "redis://:cache-secret@" + mr.Addr() + "/2",
		Addr: "127.0.0.1:1",
	})
	if err != nil {
		t.Fatalf("Open(URL) failed: %v", err)
	}
	defer func() { _ = c.Close() }()

	opts := c.Client().Options()
	if opts.PoolSize != 20 {
		t.Fatalf("default PoolSize = %d, want 20", opts.PoolSize)
	}
	if opts.DialTimeout != 5*time.Second || opts.ReadTimeout != 3*time.Second || opts.WriteTimeout != 3*time.Second {
		t.Fatalf("unexpected default timeouts: dial=%v read=%v write=%v", opts.DialTimeout, opts.ReadTimeout, opts.WriteTimeout)
	}
	if opts.DB != 2 {
		t.Fatalf("DB = %d, want 2", opts.DB)
	}

	if err := c.Ping(ctx); err != nil {
		t.Fatalf("Ping failed: %v", err)
	}

	if err := c.Client().Set(ctx, "k1", "v1", 0).Err(); err != nil {
		t.Fatalf("Set failed: %v", err)
	}
	got, err := c.Client().Get(ctx, "k1").Result()
	if err != nil {
		t.Fatalf("Get failed: %v", err)
	}
	if got != "v1" {
		t.Fatalf("Get = %q, want %q", got, "v1")
	}
	if mr.DB(2).Exists("k1") != true {
		t.Fatalf("expected key k1 to be stored in DB 2")
	}
}

func TestOpen_URLOverridesNonZeroOptions(t *testing.T) {
	mr := miniredis.RunT(t)
	ctx := context.Background()

	c, err := Open(ctx, ECacheConfig{
		URL:          "redis://" + mr.Addr() + "/0",
		PoolSize:     32,
		DialTimeout:  4 * time.Second,
		ReadTimeout:  2 * time.Second,
		WriteTimeout: 2500 * time.Millisecond,
	})
	if err != nil {
		t.Fatalf("Open(URL with overrides) failed: %v", err)
	}
	defer func() { _ = c.Close() }()

	opts := c.Client().Options()
	if opts.PoolSize != 32 {
		t.Fatalf("PoolSize = %d, want 32", opts.PoolSize)
	}
	if opts.DialTimeout != 4*time.Second {
		t.Fatalf("DialTimeout = %v, want 4s", opts.DialTimeout)
	}
	if opts.ReadTimeout != 2*time.Second {
		t.Fatalf("ReadTimeout = %v, want 2s", opts.ReadTimeout)
	}
	if opts.WriteTimeout != 2500*time.Millisecond {
		t.Fatalf("WriteTimeout = %v, want 2.5s", opts.WriteTimeout)
	}
}
