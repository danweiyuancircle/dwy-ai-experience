package downloads

import (
	"context"
	"errors"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// QuotaProvider 定义与下载凭证同事务执行的配额冻结、结算、补扣与释放回调。
// 实现方必须使用传入的 tx，禁止在回调内自行提交或开启独立事务。
type QuotaProvider interface {
	// Reserve 冻结足额流量并返回 JSON 可序列化的分配来源凭证。
	Reserve(ctx context.Context, tx *gorm.DB, row *EDownload) (HoldMap, error)
	// Settle 结算累计实际流量并释放冻结。
	Settle(ctx context.Context, tx *gorm.DB, row *EDownload, amount int64) error
	// ChargeExtra 对已释放后迟到的单笔下载请求执行补扣。
	ChargeExtra(ctx context.Context, tx *gorm.DB, row *EDownload, amount int64) error
	// Release 释放从未产生流量的过期冻结。
	Release(ctx context.Context, tx *gorm.DB, row *EDownload) error
}

// DownloadRepository 定义下载记录、日志进度与幂等入账的持久化边界。
// 配额回调必须与冻结或请求去重在同一个原子事务内完成。
type DownloadRepository interface {
	Create(ctx context.Context, row *EDownload, quota QuotaProvider) error
	Get(ctx context.Context, userID int64, qid string) (*EDownload, error)
	Processed(ctx context.Context, bucket string) (map[string]struct{}, error)
	Complete(ctx context.Context, bucket, key string) error
	Record(ctx context.Context, event EDownloadEvent, quota QuotaProvider) error
	Expire(ctx context.Context, bucket string, cutoff time.Time, quota QuotaProvider) error
}

// EGORMDownloadRepository 基于 *gorm.DB 实现 DownloadRepository。
// 每笔请求独立事务并锁定对应下载行（非 SQLite 方言使用 SELECT ... FOR UPDATE），
// 进程中断后可安全从不可变日志开头重放。
type EGORMDownloadRepository struct {
	db *gorm.DB
}

// NewGORMDownloadRepository 使用已初始化的 *gorm.DB 创建下载仓储。
func NewGORMDownloadRepository(db *gorm.DB) *EGORMDownloadRepository {
	return &EGORMDownloadRepository{db: db}
}

// Create 在同一事务内执行配额冻结与下载记录落库。
func (r *EGORMDownloadRepository) Create(ctx context.Context, row *EDownload, quota QuotaProvider) error {
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		hold, err := quota.Reserve(ctx, tx, row)
		if err != nil {
			return err
		}
		if hold == nil {
			hold = HoldMap{}
		}
		row.Hold = hold
		return tx.Create(row).Error
	})
}

// Get 按用户 ID 与下载编号查询计量结果，未找到返回 (nil, nil)。
func (r *EGORMDownloadRepository) Get(ctx context.Context, userID int64, qid string) (*EDownload, error) {
	var row EDownload
	err := r.db.WithContext(ctx).
		Where("qid = ? AND user_id = ?", qid, userID).
		First(&row).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &row, nil
}

// Processed 返回指定桶已完整消费的访问日志键集合。
func (r *EGORMDownloadRepository) Processed(ctx context.Context, bucket string) (map[string]struct{}, error) {
	var keys []string
	err := r.db.WithContext(ctx).
		Model(&EDownloadProcessedLog{}).
		Where("bucket = ?", bucket).
		Pluck("key", &keys).Error
	if err != nil {
		return nil, err
	}
	result := make(map[string]struct{}, len(keys))
	for _, k := range keys {
		result[k] = struct{}{}
	}
	return result, nil
}

// Complete 在整份不可变日志处理完毕后幂等标记该日志已完成。
func (r *EGORMDownloadRepository) Complete(ctx context.Context, bucket, key string) error {
	return r.db.WithContext(ctx).
		Clauses(clause.OnConflict{DoNothing: true}).
		Create(&EDownloadProcessedLog{Bucket: bucket, Key: key}).Error
}

// Record 幂等记录单次云端对象响应并触发对应的结算或迟到补扣。
// 若下载记录不存在或 (bucket, object_key, signature_hash) 不匹配，静默忽略。
func (r *EGORMDownloadRepository) Record(ctx context.Context, event EDownloadEvent, quota QuotaProvider) error {
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		row, err := lockDownloadByQID(tx, event.QID)
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil
		}
		if err != nil {
			return err
		}
		if row.Bucket != event.Bucket || row.ObjectKey != event.Key || row.SignatureHash != event.SignatureHash {
			return nil
		}

		// 以联合主键 (bucket, request_id) 去重，单次云请求仅入账一次。
		res := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&EDownloadReceipt{
			Bucket:    event.Bucket,
			RequestID: event.RequestID,
			QID:       row.QID,
			Sent:      event.Sent,
		})
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected == 0 {
			return nil
		}

		row.ActualBytes += event.Sent
		row.RequestCount++

		if row.Released {
			if err := quota.ChargeExtra(ctx, tx, row, event.Sent); err != nil {
				return err
			}
		} else if row.ActualBytes >= row.FileSize {
			if err := quota.Settle(ctx, tx, row, row.ActualBytes); err != nil {
				return err
			}
			row.Released = true
		}

		return tx.Model(row).
			Where("qid = ?", row.QID).
			Updates(map[string]any{
				"actual_bytes":  row.ActualBytes,
				"request_count": row.RequestCount,
				"released":      row.Released,
			}).Error
	})
}

// Expire 处理所有已超过宽限期且尚未释放的下载记录：有实际流量则结算，无流量则释放冻结。
// 释放后记录仍保留，继续接受后续迟到日志请求的补扣。
func (r *EGORMDownloadRepository) Expire(ctx context.Context, bucket string, cutoff time.Time, quota QuotaProvider) error {
	var pending []string
	err := r.db.WithContext(ctx).
		Model(&EDownload{}).
		Where("bucket = ? AND released = ? AND expires_at <= ?", bucket, false, cutoff.UTC()).
		Pluck("qid", &pending).Error
	if err != nil {
		return err
	}

	for _, qid := range pending {
		err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
			row, err := lockDownloadByQID(tx, qid)
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return nil
			}
			if err != nil {
				return err
			}
			if row.Released {
				return nil
			}
			if row.ActualBytes > 0 {
				if err := quota.Settle(ctx, tx, row, row.ActualBytes); err != nil {
					return err
				}
			} else {
				if err := quota.Release(ctx, tx, row); err != nil {
					return err
				}
			}
			return tx.Model(row).
				Where("qid = ?", row.QID).
				Update("released", true).Error
		})
		if err != nil {
			return err
		}
	}
	return nil
}

// lockDownloadByQID 查询下载行；在 PostgreSQL 等支持行锁的方言下附加 FOR UPDATE，
// SQLite 不支持 FOR UPDATE 子句且由单写事务串行化，因此按方言自适应。
func lockDownloadByQID(tx *gorm.DB, qid string) (*EDownload, error) {
	query := tx
	if tx.Dialector != nil && tx.Dialector.Name() != "sqlite" {
		query = query.Clauses(clause.Locking{Strength: "UPDATE"})
	}
	var row EDownload
	if err := query.Where("qid = ?", qid).First(&row).Error; err != nil {
		return nil, err
	}
	return &row, nil
}
