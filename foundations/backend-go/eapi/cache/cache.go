package cache

import (
	"context"
	"errors"
	"fmt"
	"net/url"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"
)

const (
	defaultPoolSize     = 20
	defaultDialTimeout  = 5 * time.Second
	defaultReadTimeout  = 3 * time.Second
	defaultWriteTimeout = 3 * time.Second
)

// ECacheConfig 定义 Redis 客户端连接与超时配置。
type ECacheConfig struct {
	URL          string        // redis://... 或 rediss://...，优先于 Addr
	Addr         string        // host:port
	Password     string
	DB           int
	PoolSize     int           // <=0 默认 20
	DialTimeout  time.Duration // <=0 默认 5s
	ReadTimeout  time.Duration // <=0 默认 3s
	WriteTimeout time.Duration // <=0 默认 3s
}

// ECache 封装 go-redis 客户端及健康探活与关闭。
type ECache struct {
	client *redis.Client
}

// Open 根据配置创建 Redis 客户端并立即执行 Ping 验证可达性；探活失败时自动关闭客户端防止连接泄漏。
func Open(ctx context.Context, cfg ECacheConfig) (*ECache, error) {
	rawURL := strings.TrimSpace(cfg.URL)
	addr := strings.TrimSpace(cfg.Addr)
	if rawURL == "" && addr == "" {
		return nil, errors.New("cache: either URL or Addr is required")
	}

	var (
		opts *redis.Options
		err  error
	)
	if rawURL != "" {
		opts, err = redis.ParseURL(rawURL)
		if err != nil {
			// url.Error.URL 可能包含明文密码，仅暴露底层原因避免泄露凭据。
			var urlErr *url.Error
			if errors.As(err, &urlErr) {
				return nil, fmt.Errorf("cache: invalid redis URL: %w", urlErr.Err)
			}
			return nil, fmt.Errorf("cache: invalid redis URL: %w", err)
		}
	} else {
		opts = &redis.Options{
			Addr:     addr,
			Password: cfg.Password,
			DB:       cfg.DB,
		}
	}

	applyPoolAndTimeouts(opts, cfg)

	client := redis.NewClient(opts)
	if err := client.Ping(ctx).Err(); err != nil {
		_ = client.Close()
		return nil, fmt.Errorf("cache: ping failed: %w", err)
	}

	return &ECache{client: client}, nil
}

// Client 返回底层 *redis.Client，供业务层直接执行 Redis 命令。
func (c *ECache) Client() *redis.Client {
	return c.client
}

// Ping 检查 Redis 连接是否可用。
func (c *ECache) Ping(ctx context.Context) error {
	return c.client.Ping(ctx).Err()
}

// Close 关闭底层 Redis 客户端连接池。
func (c *ECache) Close() error {
	return c.client.Close()
}

func applyPoolAndTimeouts(opts *redis.Options, cfg ECacheConfig) {
	if cfg.PoolSize > 0 {
		opts.PoolSize = cfg.PoolSize
	} else if opts.PoolSize <= 0 {
		opts.PoolSize = defaultPoolSize
	}

	if cfg.DialTimeout > 0 {
		opts.DialTimeout = cfg.DialTimeout
	} else if opts.DialTimeout <= 0 {
		opts.DialTimeout = defaultDialTimeout
	}

	if cfg.ReadTimeout > 0 {
		opts.ReadTimeout = cfg.ReadTimeout
	} else if opts.ReadTimeout <= 0 {
		opts.ReadTimeout = defaultReadTimeout
	}

	if cfg.WriteTimeout > 0 {
		opts.WriteTimeout = cfg.WriteTimeout
	} else if opts.WriteTimeout <= 0 {
		opts.WriteTimeout = defaultWriteTimeout
	}
}
