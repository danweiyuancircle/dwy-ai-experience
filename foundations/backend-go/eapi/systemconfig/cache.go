package systemconfig

import (
	"context"
	"errors"
	"fmt"
	"log/slog"

	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"
)

// compareAndReplaceWithTTLScript 仅当当前值仍等于损坏旧值或键已不存在时才写入合法新值并设置 TTL，
// 防止自愈回源覆盖并发 PATCH 刚刚写穿的新配置。
var compareAndReplaceWithTTLScript = redis.NewScript(`
local cur = redis.call("GET", KEYS[1])
if cur == false or cur == ARGV[1] then
	redis.call("SET", KEYS[1], ARGV[2], "PX", ARGV[3])
	return 1
end
return 0
`)

// EConfigCache 按应用前缀隔离运行期系统配置缓存，Redis 连接生命周期由宿主管理。
type EConfigCache struct {
	rdb    redis.Cmdable
	cfg    EConfigCacheConfig
	logger *slog.Logger
}

// NewConfigCache 创建并校验 EConfigCache 实例。
func NewConfigCache(rdb redis.Cmdable, cfg EConfigCacheConfig) (*EConfigCache, error) {
	if rdb == nil {
		return nil, errors.New("systemconfig: redis client must not be nil")
	}
	resolved := cfg.WithDefaults()
	if err := resolved.Validate(); err != nil {
		return nil, err
	}
	return &EConfigCache{
		rdb:    rdb,
		cfg:    resolved,
		logger: slog.Default(),
	}, nil
}

// Key 返回指定配置场景在 Redis 中的完整键名。
func (c *EConfigCache) Key(groupKey string) string {
	return fmt.Sprintf("%s:sysconfig:%s", c.cfg.Prefix, groupKey)
}

// GetCachedJSON 从 Redis 读取配置 JSON；未命中时返回 (nil, false, nil)。
func (c *EConfigCache) GetCachedJSON(ctx context.Context, groupKey string) ([]byte, bool, error) {
	raw, err := c.rdb.Get(ctx, c.Key(groupKey)).Bytes()
	if errors.Is(err, redis.Nil) {
		return nil, false, nil
	}
	if err != nil {
		return nil, false, err
	}
	return raw, true, nil
}

// GetCached 读取运行期配置：优先读 Redis 缓存，未命中时回源查表并用 SET NX EX 回填；
// 缓存命中但反序列化或校验失败时回源查表并用 Lua CAS 原子修复，防止覆盖并发 PATCH 的新值；
// 任意缺失或校验失败均降级返回 fallback，确保业务读路径可用。
func GetCached[T any](
	ctx context.Context,
	cache *EConfigCache,
	db *gorm.DB,
	groupKey string,
	validate func(map[string]any) (T, error),
	fallback T,
) T {
	log := slog.Default()
	if cache != nil && cache.logger != nil {
		log = cache.logger
	}

	var (
		corrupted    bool
		corruptedRaw string
	)

	if cache != nil {
		raw, hit, err := cache.GetCachedJSON(ctx, groupKey)
		if err != nil {
			log.Warn("read system config cache failed, falling back to db", "group_key", groupKey, "error", err)
		} else if hit {
			if m, decErr := decodeJSONMapNormalized(raw); decErr == nil {
				if cfg, valErr := validate(m); valErr == nil {
					return cfg
				} else {
					log.Warn("cached system config validation failed, falling back to db", "group_key", groupKey, "error", valErr)
					corrupted = true
					corruptedRaw = string(raw)
				}
			} else {
				log.Warn("cached system config json decode failed, falling back to db", "group_key", groupKey, "error", decErr)
				corrupted = true
				corruptedRaw = string(raw)
			}
		}
	}

	data, err := LoadGroupValues(ctx, db, groupKey)
	if err != nil {
		log.Warn("load system config from db failed, using fallback", "group_key", groupKey, "error", err)
		return fallback
	}
	if data == nil {
		log.Warn("system config group missing in db, using fallback", "group_key", groupKey)
		return fallback
	}

	cfg, err := validate(data)
	if err != nil {
		log.Warn("system config validation failed, using fallback", "group_key", groupKey, "error", err)
		return fallback
	}

	if cache != nil {
		if payload, marshalErr := marshalConfigMap(data); marshalErr == nil {
			if corrupted {
				if _, casErr := compareAndReplaceWithTTLScript.Run(
					ctx,
					cache.rdb,
					[]string{cache.Key(groupKey)},
					corruptedRaw,
					string(payload),
					cache.cfg.TTL.Milliseconds(),
				).Int64(); casErr != nil {
					log.Warn("repair corrupted system config cache failed", "group_key", groupKey, "error", casErr)
				}
			} else {
				// SET NX 仅填空位，防止并发 PATCH 已写穿的新值被旧回源覆盖。
				if setErr := cache.rdb.SetNX(ctx, cache.Key(groupKey), string(payload), cache.cfg.TTL).Err(); setErr != nil {
					log.Warn("backfill system config cache failed", "group_key", groupKey, "error", setErr)
				}
			}
		}
	}
	return cfg
}

// WriteCachedConfig 覆盖写入配置缓存（write-through），仅在 PATCH 提交成功后调用。
// 失败直接返回错误，由调用方决定降级调用 InvalidateCachedConfig 清理旧缓存。
func (c *EConfigCache) WriteCachedConfig(ctx context.Context, groupKey string, payload string) error {
	return c.rdb.Set(ctx, c.Key(groupKey), payload, c.cfg.TTL).Err()
}

// InvalidateCachedConfig 删除指定配置场景的缓存键，用于写穿失败降级或人工清缓存。
func (c *EConfigCache) InvalidateCachedConfig(ctx context.Context, groupKey string) error {
	if err := c.rdb.Del(ctx, c.Key(groupKey)).Err(); err != nil {
		c.logger.Warn("invalidate system config cache failed", "group_key", groupKey, "error", err)
		return err
	}
	return nil
}
