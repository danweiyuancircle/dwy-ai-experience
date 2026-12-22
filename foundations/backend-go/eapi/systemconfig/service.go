package systemconfig

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"strconv"
	"strings"
	"sync"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

const (
	secMinute = 60
	secHour   = 3600
	secDay    = 86400
	sizeKB    = 1024
	sizeMB    = 1024 * 1024
	sizeGB    = 1024 * 1024 * 1024
)

// GroupValidator 定义整组配置提交时的业务级跨字段校验函数。
// 入参为整组合并后的 {field_key: value} 映射，返回非 nil 错误将中止整组写入。
type GroupValidator func(values map[string]any) error

// EConfigHighlight 表示配置中心卡片上单条可读摘要。
type EConfigHighlight struct {
	Label string `json:"label"`
	Text  string `json:"text"`
}

// EConfigGroupBrief 表示配置中心场景列表项。
type EConfigGroupBrief struct {
	GroupKey         string             `json:"group_key"`
	GroupTitle       string             `json:"group_title"`
	GroupDescription string             `json:"group_description"`
	GroupPurpose     string             `json:"group_purpose"`
	GroupScene       string             `json:"group_scene"`
	GroupImpact      string             `json:"group_impact"`
	GroupLevel       string             `json:"group_level"`
	GroupKind        string             `json:"group_kind"`
	LevelSort        int                `json:"level_sort"`
	KindSort         int                `json:"kind_sort"`
	ItemCount        int                `json:"item_count"`
	GroupAdvanced    bool               `json:"group_advanced"`
	ConfirmOnSave    bool               `json:"confirm_on_save"`
	UpdatedAt        string             `json:"updated_at"`
	Highlights       []EConfigHighlight `json:"highlights"`
}

// EConfigGroupListPayload 表示配置场景列表响应体。
type EConfigGroupListPayload struct {
	Items []EConfigGroupBrief `json:"items"`
}

// EConfigFieldRow 表示单个配置项详情响应。
type EConfigFieldRow struct {
	GroupKey     string   `json:"group_key"`
	FieldKey     string   `json:"field_key"`
	Label        string   `json:"label"`
	Help         string   `json:"help"`
	ValueType    string   `json:"value_type"`
	Value        any      `json:"value"`
	DefaultValue any      `json:"default_value"`
	MinValue     *float64 `json:"min_value"`
	MaxValue     *float64 `json:"max_value"`
	MaxLength    *int     `json:"max_length"`
	EnumOptions  []string `json:"enum_options"`
	Unit         string   `json:"unit"`
	Required     bool     `json:"required"`
	SortOrder    int      `json:"sort_order"`
	UpdatedAt    string   `json:"updated_at"`
}

// EConfigGroupDetail 表示配置场景及其全部字段详情。
type EConfigGroupDetail struct {
	GroupKey         string            `json:"group_key"`
	GroupTitle       string            `json:"group_title"`
	GroupDescription string            `json:"group_description"`
	Items            []EConfigFieldRow `json:"items"`
}

// EConfigFieldChange 表示整组保存请求中的单个字段变更。
type EConfigFieldChange struct {
	FieldKey string `json:"field_key"`
	Value    any    `json:"value"`
}

// EConfigGroupUpdate 表示一次保存一个配置场景的请求体。
type EConfigGroupUpdate struct {
	Items []EConfigFieldChange `json:"items"`
}

// ESystemConfigService 提供配置中心的场景查询、事务化整组校验写入与缓存写穿服务。
type ESystemConfigService struct {
	db           *gorm.DB
	cache        *EConfigCache
	cfg          EConfigCenterConfig
	mu           sync.RWMutex
	validators   map[string]GroupValidator
	groupLocksMu sync.Mutex
	groupLocks   map[string]*sync.Mutex
	nowFunc      func() time.Time
	logger       *slog.Logger
}

// NewService 创建 ESystemConfigService。
// validators 的键声明允许开放给配置中心的 group_key；对应函数可为 nil 表示无额外跨字段校验。
func NewService(
	db *gorm.DB,
	cache *EConfigCache,
	cfg EConfigCenterConfig,
	validators map[string]GroupValidator,
) (*ESystemConfigService, error) {
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	reg := make(map[string]GroupValidator, len(validators))
	for k, fn := range validators {
		reg[k] = fn
	}
	return &ESystemConfigService{
		db:         db,
		cache:      cache,
		cfg:        cfg,
		validators: reg,
		groupLocks: make(map[string]*sync.Mutex),
		nowFunc:    dt.Now,
		logger:     slog.Default(),
	}, nil
}

// RegisterGroup 动态注册开放给配置中心的场景及其可选整组校验函数。
func (s *ESystemConfigService) RegisterGroup(groupKey string, validator GroupValidator) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.validators[groupKey] = validator
}

// HasGroup 判断指定 group_key 是否已在服务中注册开放。
func (s *ESystemConfigService) HasGroup(groupKey string) bool {
	s.mu.RLock()
	defer s.mu.RUnlock()
	_, ok := s.validators[groupKey]
	return ok
}

func (s *ESystemConfigService) lookupValidator(groupKey string) (GroupValidator, bool) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	v, ok := s.validators[groupKey]
	return v, ok
}

func (s *ESystemConfigService) lockGroup(groupKey string) func() {
	s.groupLocksMu.Lock()
	if s.groupLocks == nil {
		s.groupLocks = make(map[string]*sync.Mutex)
	}
	mu, ok := s.groupLocks[groupKey]
	if !ok {
		mu = &sync.Mutex{}
		s.groupLocks[groupKey] = mu
	}
	s.groupLocksMu.Unlock()

	mu.Lock()
	return mu.Unlock
}

// FetchGroups 查询出现在配置中心列表中的全部已注册场景（group_listed=true），
// 按 level_sort, kind_sort, group_key, sort_order 排序，并截取前 HighlightLimit 条生成可读摘要。
func (s *ESystemConfigService) FetchGroups(ctx context.Context) ([]EConfigGroupBrief, error) {
	s.mu.RLock()
	keys := make([]string, 0, len(s.validators))
	for k := range s.validators {
		keys = append(keys, k)
	}
	s.mu.RUnlock()
	if len(keys) == 0 {
		return []EConfigGroupBrief{}, nil
	}

	var rows []ESystemConfigItem
	if err := s.db.WithContext(ctx).
		Where("group_listed = ? AND group_key IN ?", true, keys).
		Order("level_sort ASC, kind_sort ASC, group_key ASC, sort_order ASC").
		Find(&rows).Error; err != nil {
		return nil, err
	}

	buckets := bucketRows(rows)
	briefs := make([]EConfigGroupBrief, 0, len(buckets))
	for _, items := range buckets {
		brief, err := toGroupBrief(items, s.cfg.HighlightLimit)
		if err != nil {
			return nil, err
		}
		briefs = append(briefs, brief)
	}
	return briefs, nil
}

// FetchGroup 查询单个已注册配置场景及其按 sort_order 排序的全部字段。
func (s *ESystemConfigService) FetchGroup(ctx context.Context, groupKey string) (*EConfigGroupDetail, error) {
	if !s.HasGroup(groupKey) {
		return nil, eapierrors.NotFound("配置场景")
	}
	return s.fetchGroupFromDB(ctx, groupKey)
}

func (s *ESystemConfigService) fetchGroupFromDB(ctx context.Context, groupKey string) (*EConfigGroupDetail, error) {
	var rows []ESystemConfigItem
	if err := s.db.WithContext(ctx).
		Where("group_key = ?", groupKey).
		Order("sort_order ASC").
		Find(&rows).Error; err != nil {
		return nil, err
	}
	if len(rows) == 0 {
		return nil, eapierrors.NotFound(fmt.Sprintf("配置场景 '%s'", groupKey))
	}
	fieldRows := make([]EConfigFieldRow, 0, len(rows))
	for _, row := range rows {
		fr, err := toFieldRow(row)
		if err != nil {
			return nil, err
		}
		fieldRows = append(fieldRows, fr)
	}
	first := rows[0]
	return &EConfigGroupDetail{
		GroupKey:         first.GroupKey,
		GroupTitle:       first.GroupTitle,
		GroupDescription: first.GroupDescription,
		Items:            fieldRows,
	}, nil
}

// PatchGroupValues 在事务内原子更新一个场景中的若干字段。
// 校验重复 field_key、字段存在性、行级类型与边界以及整组自定义校验器；任一项不合法即整组回滚。
// 提交成功后自动写穿缓存，写穿失败则降级失效旧缓存。
func (s *ESystemConfigService) PatchGroupValues(
	ctx context.Context,
	groupKey string,
	changes []EConfigFieldChange,
) (*EConfigGroupDetail, error) {
	validator, ok := s.lookupValidator(groupKey)
	if !ok {
		return nil, eapierrors.NotFound("配置场景")
	}
	if len(changes) < 1 || len(changes) > maxGroupChanges {
		return nil, eapierrors.Business(
			CodeConfigValidationFailed,
			fmt.Sprintf("单次修改字段数必须在 1 到 %d 之间", maxGroupChanges),
		)
	}

	// 按组串行化事务与缓存写穿，防止并发 PATCH 乱序将旧值覆盖到 Redis。
	unlock := s.lockGroup(groupKey)
	defer unlock()

	var committedValues map[string]any

	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		query := tx.Where("group_key = ?", groupKey).Order("sort_order ASC")
		if tx.Dialector.Name() != "sqlite" {
			query = query.Clauses(clause.Locking{Strength: "UPDATE"})
		}

		var rows []ESystemConfigItem
		if err := query.Find(&rows).Error; err != nil {
			return err
		}
		if len(rows) == 0 {
			return eapierrors.NotFound(fmt.Sprintf("配置场景 '%s'", groupKey))
		}

		byKey := make(map[string]*ESystemConfigItem, len(rows))
		values := make(map[string]any, len(rows))
		for i := range rows {
			byKey[rows[i].FieldKey] = &rows[i]
			val, err := rows[i].ParsedValue()
			if err != nil {
				return err
			}
			values[rows[i].FieldKey] = val
		}

		type pendingUpdate struct {
			item      *ESystemConfigItem
			valueJSON string
		}
		pending := make([]pendingUpdate, 0, len(changes))
		seen := make(map[string]struct{}, len(changes))

		for _, ch := range changes {
			if _, dup := seen[ch.FieldKey]; dup {
				return eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("字段 %s 重复提交", ch.FieldKey))
			}
			seen[ch.FieldKey] = struct{}{}

			item, ok := byKey[ch.FieldKey]
			if !ok {
				return eapierrors.NotFound(fmt.Sprintf("配置项 '%s.%s'", groupKey, ch.FieldKey))
			}
			validated, err := ValidateItemValue(*item, ch.Value)
			if err != nil {
				return err
			}
			encoded, err := json.Marshal(validated)
			if err != nil {
				return err
			}
			values[ch.FieldKey] = validated
			pending = append(pending, pendingUpdate{item: item, valueJSON: string(encoded)})
		}

		if validator != nil {
			if err := validator(values); err != nil {
				if _, ok := eapierrors.As(err); ok {
					return err
				}
				msg := err.Error()
				if msg == "" {
					msg = "配置不符合应用约束"
				}
				return eapierrors.Business(CodeConfigValidationFailed, msg)
			}
		}

		now := s.nowFunc()
		for _, p := range pending {
			if err := tx.Model(&ESystemConfigItem{}).
				Where("id = ?", p.item.ID).
				Updates(map[string]any{
					"value":      p.valueJSON,
					"updated_at": now,
				}).Error; err != nil {
				return err
			}
		}
		committedValues = values
		return nil
	})
	if err != nil {
		return nil, err
	}

	if s.cache != nil {
		s.writeThroughCache(ctx, groupKey, committedValues)
	}
	return s.fetchGroupFromDB(ctx, groupKey)
}

func (s *ESystemConfigService) writeThroughCache(ctx context.Context, groupKey string, values map[string]any) {
	if values == nil {
		_ = s.cache.InvalidateCachedConfig(ctx, groupKey)
		return
	}
	payload, err := marshalConfigMap(values)
	if err != nil {
		s.logger.Warn("marshal system config for cache failed, invalidating", "group_key", groupKey, "error", err)
		_ = s.cache.InvalidateCachedConfig(ctx, groupKey)
		return
	}
	if err := s.cache.WriteCachedConfig(ctx, groupKey, string(payload)); err != nil {
		s.logger.Warn("write-through system config cache failed, invalidating", "group_key", groupKey, "error", err)
		_ = s.cache.InvalidateCachedConfig(ctx, groupKey)
	}
}

// FormatConfigDisplay 将存库标量值格式化为面向管理员的可读展示文本。
// 规则：空值为“未设置”，bool 为“开/关”，秒按整天/整小时/整分钟换算，字节按 1024 换算为 GB/MB/KB/B。
func FormatConfigDisplay(value any, unit, valueType string) string {
	if value == nil {
		return "未设置"
	}
	if s, ok := value.(string); ok && s == "" {
		return "未设置"
	}
	if valueType == ValueTypeBool {
		if b, ok := value.(bool); ok {
			if b {
				return "开"
			}
			return "关"
		}
	}
	if b, ok := value.(bool); ok {
		if b {
			return "开"
		}
		return "关"
	}
	if unit == "秒" {
		if iv, ok := toStrictInt64(value); ok {
			return formatSeconds(iv)
		}
	}
	if unit == "字节" {
		if iv, ok := toStrictInt64(value); ok {
			return formatBytes(iv)
		}
	}

	var text string
	switch v := value.(type) {
	case float64:
		text = strconv.FormatFloat(v, 'g', -1, 64)
	case float32:
		text = strconv.FormatFloat(float64(v), 'g', -1, 32)
	default:
		text = fmt.Sprint(v)
	}
	if unit != "" {
		return text + " " + unit
	}
	return text
}

func formatSeconds(seconds int64) string {
	if seconds >= secDay && seconds%secDay == 0 {
		return fmt.Sprintf("%d 天", seconds/secDay)
	}
	if seconds >= secHour && seconds%secHour == 0 {
		return fmt.Sprintf("%d 小时", seconds/secHour)
	}
	if seconds >= secMinute && seconds%secMinute == 0 {
		return fmt.Sprintf("%d 分钟", seconds/secMinute)
	}
	return fmt.Sprintf("%d 秒", seconds)
}

func formatBytes(size int64) string {
	units := []struct {
		name string
		div  int64
	}{
		{"GB", sizeGB},
		{"MB", sizeMB},
		{"KB", sizeKB},
	}
	for _, u := range units {
		if size >= u.div && size%u.div == 0 {
			return fmt.Sprintf("%d %s", size/u.div, u.name)
		}
		if size >= u.div {
			raw := fmt.Sprintf("%.2f", float64(size)/float64(u.div))
			raw = strings.TrimRight(raw, "0")
			raw = strings.TrimRight(raw, ".")
			return fmt.Sprintf("%s %s", raw, u.name)
		}
	}
	return fmt.Sprintf("%d B", size)
}

func bucketRows(rows []ESystemConfigItem) [][]ESystemConfigItem {
	var groups [][]ESystemConfigItem
	var current []ESystemConfigItem
	currentKey := ""
	for _, row := range rows {
		if row.GroupKey != currentKey {
			if len(current) > 0 {
				groups = append(groups, current)
			}
			current = []ESystemConfigItem{row}
			currentKey = row.GroupKey
			continue
		}
		current = append(current, row)
	}
	if len(current) > 0 {
		groups = append(groups, current)
	}
	return groups
}

func toGroupBrief(items []ESystemConfigItem, highlightLimit int) (EConfigGroupBrief, error) {
	first := items[0]
	latest := first.UpdatedAt
	for _, item := range items[1:] {
		if item.UpdatedAt.After(latest) {
			latest = item.UpdatedAt
		}
	}

	limit := min(highlightLimit, len(items))
	highlights := make([]EConfigHighlight, 0, limit)
	for _, item := range items[:limit] {
		val, err := item.ParsedValue()
		if err != nil {
			return EConfigGroupBrief{}, err
		}
		highlights = append(highlights, EConfigHighlight{
			Label: item.Label,
			Text:  FormatConfigDisplay(val, item.Unit, item.ValueType),
		})
	}

	return EConfigGroupBrief{
		GroupKey:         first.GroupKey,
		GroupTitle:       first.GroupTitle,
		GroupDescription: first.GroupDescription,
		GroupPurpose:     first.GroupPurpose,
		GroupScene:       first.GroupScene,
		GroupImpact:      first.GroupImpact,
		GroupLevel:       first.GroupLevel,
		GroupKind:        first.GroupKind,
		LevelSort:        first.LevelSort,
		KindSort:         first.KindSort,
		ItemCount:        len(items),
		GroupAdvanced:    first.GroupAdvanced,
		ConfirmOnSave:    first.ConfirmOnSave,
		UpdatedAt:        latest.Format(time.RFC3339),
		Highlights:       highlights,
	}, nil
}

func toFieldRow(item ESystemConfigItem) (EConfigFieldRow, error) {
	val, err := item.ParsedValue()
	if err != nil {
		return EConfigFieldRow{}, err
	}
	defVal, err := item.ParsedDefaultValue()
	if err != nil {
		return EConfigFieldRow{}, err
	}
	opts, err := item.ParsedEnumOptions()
	if err != nil {
		return EConfigFieldRow{}, err
	}
	return EConfigFieldRow{
		GroupKey:     item.GroupKey,
		FieldKey:     item.FieldKey,
		Label:        item.Label,
		Help:         item.Help,
		ValueType:    item.ValueType,
		Value:        val,
		DefaultValue: defVal,
		MinValue:     item.MinValue,
		MaxValue:     item.MaxValue,
		MaxLength:    item.MaxLength,
		EnumOptions:  opts,
		Unit:         item.Unit,
		Required:     item.Required,
		SortOrder:    item.SortOrder,
		UpdatedAt:    item.UpdatedAt.Format(time.RFC3339),
	}, nil
}
