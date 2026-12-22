package apikey

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

const (
	accessKeyPrefix      = "AK"
	accessKeyRandomBytes = 15 // 30 位 hex + "AK" = 32 位
	signSecretBytes      = 32 // 64 位 hex
)

// EAPIKeyService 提供按 (user_id, client) 隔离的 API Key 查询、创建、重置与吊销服务。
type EAPIKeyService struct {
	db      *gorm.DB
	nowFunc func() time.Time
}

// NewService 创建 EAPIKeyService 实例。
func NewService(db *gorm.DB) *EAPIKeyService {
	return &EAPIKeyService{
		db:      db,
		nowFunc: dt.Now,
	}
}

// GetKey 按用户与客户端查询 API Key；不存在时返回 (nil, nil)。
func (s *EAPIKeyService) GetKey(ctx context.Context, userID int64, client string) (*EAPIKey, error) {
	var key EAPIKey
	err := s.db.WithContext(ctx).
		Where("user_id = ? AND client = ?", userID, client).
		First(&key).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &key, nil
}

// CreateKey 为指定用户和客户端创建 API Key（每用户每客户端最多 1 行）。
// 已存在时返回 422 EError(KEY_EXISTS)。
func (s *EAPIKeyService) CreateKey(ctx context.Context, userID int64, client string) (*EAPIKey, error) {
	existing, err := s.GetKey(ctx, userID, client)
	if err != nil {
		return nil, err
	}
	if existing != nil {
		return nil, eapierrors.Business(CodeKeyExists, "已有 API Key，请先重置再创建")
	}

	ak, err := newAccessKey()
	if err != nil {
		return nil, err
	}
	sk, err := newSignSecret()
	if err != nil {
		return nil, err
	}

	now := s.nowFunc()
	key := &EAPIKey{
		UUID:       uuid.NewString(),
		UserID:     userID,
		Client:     client,
		AccessKey:  ak,
		SignSecret: sk,
		CreatedAt:  now,
		UpdatedAt:  now,
	}
	if err := s.db.WithContext(ctx).Create(key).Error; err != nil {
		// 并发写命中唯一约束时复查确认，返回统一业务错误码。
		if check, getErr := s.GetKey(ctx, userID, client); getErr == nil && check != nil {
			return nil, eapierrors.Business(CodeKeyExists, "已有 API Key")
		}
		return nil, err
	}
	return key, nil
}

// ResetKey 原地轮换指定用户和客户端的 API Key（刷新 AccessKey、SignSecret、CreatedAt 并清空最近使用记录）。
// 不存在返回 422 KEY_NOT_FOUND；已吊销返回 422 KEY_REVOKED，不允许通过自助重置解除封禁。
func (s *EAPIKeyService) ResetKey(ctx context.Context, userID int64, client string) (*EAPIKey, error) {
	var updated *EAPIKey
	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		query := tx.Where("user_id = ? AND client = ?", userID, client)
		// SQLite 不支持 FOR UPDATE，仅在支持行锁的方言上加锁。
		if tx.Dialector.Name() != "sqlite" {
			query = query.Clauses(clause.Locking{Strength: "UPDATE"})
		}

		var key EAPIKey
		if err := query.First(&key).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return eapierrors.Business(CodeKeyNotFound, "尚未创建 API Key，请先创建")
			}
			return err
		}
		if key.RevokedAt != nil {
			return eapierrors.Business(CodeKeyRevoked, "密钥已撤销")
		}

		ak, err := newAccessKey()
		if err != nil {
			return err
		}
		sk, err := newSignSecret()
		if err != nil {
			return err
		}

		now := s.nowFunc()
		key.AccessKey = ak
		key.SignSecret = sk
		key.CreatedAt = now
		key.UpdatedAt = now
		key.LastUsedAt = nil
		key.LastUsedIP = nil

		if err := tx.Save(&key).Error; err != nil {
			return err
		}
		updated = &key
		return nil
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

// RevokeKey 幂等吊销指定用户和客户端的 API Key；不存在或已吊销时直接成功返回。
func (s *EAPIKeyService) RevokeKey(ctx context.Context, userID int64, client string) error {
	now := s.nowFunc()
	return s.db.WithContext(ctx).
		Model(&EAPIKey{}).
		Where("user_id = ? AND client = ? AND revoked_at IS NULL", userID, client).
		Updates(map[string]any{
			"revoked_at": now,
			"updated_at": now,
		}).Error
}

func newAccessKey() (string, error) {
	raw, err := randomHex(accessKeyRandomBytes)
	if err != nil {
		return "", fmt.Errorf("apikey: generate access key failed: %w", err)
	}
	return accessKeyPrefix + raw, nil
}

func newSignSecret() (string, error) {
	raw, err := randomHex(signSecretBytes)
	if err != nil {
		return "", fmt.Errorf("apikey: generate sign secret failed: %w", err)
	}
	return raw, nil
}

func randomHex(nBytes int) (string, error) {
	buf := make([]byte, nBytes)
	if _, err := rand.Read(buf); err != nil {
		return "", err
	}
	return hex.EncodeToString(buf), nil
}
