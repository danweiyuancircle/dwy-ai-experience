package notify

import (
	"container/list"
	"context"
	"errors"
	"fmt"
	"sync"
)

const (
	// DefaultReceiptCapacity 是内存 LRU 去重表的默认容量。
	DefaultReceiptCapacity = 4096
	maxReceiptCapacity     = 100000
)

// EEventKey 由来源身份、应用范围与事件 ID 组成的隔离去重键。
type EEventKey struct {
	Identity string
	Scope    string
	EventID  string
}

// ReceiptStore 抽象已送达事件的去重账本；仅在目标确认发送成功后记录。
type ReceiptStore interface {
	Contains(ctx context.Context, key EEventKey) (bool, error)
	Add(ctx context.Context, key EEventKey) error
}

// EMemoryReceiptStore 是并发安全的实例内有界 LRU 去重存储；不承诺跨进程或重启持久去重。
type EMemoryReceiptStore struct {
	mu       sync.Mutex
	capacity int
	order    *list.List
	items    map[EEventKey]*list.Element
}

// NewMemoryReceiptStore 构造有界内存 LRU 去重表；capacity<=0 使用默认值 4096，上限 100000。
func NewMemoryReceiptStore(capacity int) (*EMemoryReceiptStore, error) {
	if capacity == 0 {
		capacity = DefaultReceiptCapacity
	}
	if capacity < 1 || capacity > maxReceiptCapacity {
		return nil, fmt.Errorf("notify: receipt capacity must be between 1 and %d", maxReceiptCapacity)
	}
	return &EMemoryReceiptStore{
		capacity: capacity,
		order:    list.New(),
		items:    make(map[EEventKey]*list.Element, min(capacity, 256)),
	}, nil
}

// Contains 查询 key 是否已记录，命中时刷新其在 LRU 中的新鲜度。
func (s *EMemoryReceiptStore) Contains(_ context.Context, key EEventKey) (bool, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	elem, ok := s.items[key]
	if !ok {
		return false, nil
	}
	s.order.MoveToBack(elem)
	return true, nil
}

// Add 写入成功投递的去重键，超出容量时淘汰最久未使用的记录。
func (s *EMemoryReceiptStore) Add(_ context.Context, key EEventKey) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if elem, ok := s.items[key]; ok {
		s.order.MoveToBack(elem)
		return nil
	}
	elem := s.order.PushBack(key)
	s.items[key] = elem
	if s.order.Len() > s.capacity {
		oldest := s.order.Front()
		s.order.Remove(oldest)
		delete(s.items, oldest.Value.(EEventKey))
	}
	return nil
}

// ENotificationRelay 将事件逐目标同步转发并记录已确认成功的目标；重投时仅补发尚未确认的目标。
type ENotificationRelay struct {
	notifier   *ENotifier
	receipts   ReceiptStore
	appearance *ENotificationAppearance
	mu         sync.Mutex
}

// NewNotificationRelay 构造同步中继器；receipts 为 nil 时自动创建默认容量 4096 的 EMemoryReceiptStore。
func NewNotificationRelay(notifier *ENotifier, receipts ReceiptStore, appearance *ENotificationAppearance) (*ENotificationRelay, error) {
	if notifier == nil {
		return nil, errors.New("notify: notifier must not be nil")
	}
	if receipts == nil {
		store, err := NewMemoryReceiptStore(DefaultReceiptCapacity)
		if err != nil {
			return nil, err
		}
		receipts = store
	}
	if appearance != nil {
		if err := appearance.Validate(); err != nil {
			return nil, err
		}
	}
	return &ENotificationRelay{
		notifier:   notifier,
		receipts:   receipts,
		appearance: appearance,
	}, nil
}

// Handle 逐目标去重发送事件；单个目标失败不阻塞其他目标，全部尝试完成后若存在失败则返回首个 EDeliveryError。
func (r *ENotificationRelay) Handle(ctx context.Context, event ENotificationEvent) (bool, error) {
	r.mu.Lock()
	defer r.mu.Unlock()

	accepted := false
	var firstFailure error
	defaultApp := r.appearance
	if event.Appearance != nil {
		defaultApp = event.Appearance
	}

	for _, target := range r.notifier.Targets() {
		fp, _ := r.notifier.TargetFingerprint(target)
		key := EEventKey{
			Identity: fmt.Sprintf("%s:%s:%s", event.Source, target, fp),
			Scope:    event.Scope,
			EventID:  event.EventID,
		}
		seen, err := r.receipts.Contains(ctx, key)
		if err != nil {
			return false, err
		}
		if seen {
			continue
		}

		res, err := r.notifier.Send(ctx, event.Content, ESendOptions{
			Targets:           []string{target},
			DefaultAppearance: defaultApp,
		})
		if err != nil {
			if firstFailure == nil {
				firstFailure = &EDeliveryError{Code: err.Error(), Permanent: true}
			}
			continue
		}
		delivery := res.Deliveries[0]
		if delivery.Success {
			if err := r.receipts.Add(ctx, key); err != nil {
				return false, err
			}
			accepted = true
		} else if firstFailure == nil {
			firstFailure = NewDeliveryErrorFromResult(delivery)
		}
	}

	if firstFailure != nil {
		return false, firstFailure
	}
	return accepted, nil
}

// Sink 返回可直接注入 Webhook 路由的 EventSink 函数。
func (r *ENotificationRelay) Sink() EventSink {
	return r.Handle
}
