package systemconfig

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"gorm.io/gorm"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

const (
	// 允许的配置字段值类型。
	ValueTypeInt    = "int"
	ValueTypeFloat  = "float"
	ValueTypeString = "string"
	ValueTypeBool   = "bool"
	ValueTypeEnum   = "enum"

	// CodeConfigValidationFailed 表示配置项行级校验或整组业务校验失败。
	CodeConfigValidationFailed = "CONFIG_VALIDATION_FAILED"

	// DefaultHighlightLimit 为配置中心卡片默认展示的摘要字段数量。
	DefaultHighlightLimit = 3
	// DefaultCacheTTL 为配置缓存默认有效期。
	DefaultCacheTTL = 3600 * time.Second

	maxHighlightLimit = 40
	maxCacheTTL       = 2147483647 * time.Second
	maxGroupChanges   = 40
	maxGroupKeyLen    = 128
	maxFieldKeyLen    = 64
)

var nonWhitespacePattern = regexp.MustCompile(`^\S+$`)

// EConfigCenterConfig 定义配置中心管理接口的摘要展示策略。
type EConfigCenterConfig struct {
	// HighlightLimit 为列表卡片最多展示的摘要字段数，默认 3，范围 0..40。
	HighlightLimit int
}

// DefaultCenterConfig 返回默认配置中心策略（HighlightLimit=3）。
func DefaultCenterConfig() EConfigCenterConfig {
	return EConfigCenterConfig{
		HighlightLimit: DefaultHighlightLimit,
	}
}

// Validate 校验配置中心参数是否在合法范围内。
func (c EConfigCenterConfig) Validate() error {
	if c.HighlightLimit < 0 || c.HighlightLimit > maxHighlightLimit {
		return fmt.Errorf("systemconfig: highlight_limit must be in 0..%d, got %d", maxHighlightLimit, c.HighlightLimit)
	}
	return nil
}

// EConfigCacheConfig 定义配置缓存的前缀隔离与有效期策略。
type EConfigCacheConfig struct {
	// Prefix 为应用级缓存键前缀，必填且不能包含任何空白字符。
	Prefix string
	// TTL 为缓存过期时间，默认 3600s，必须 >= 1s。
	TTL time.Duration
}

// DefaultCacheConfig 返回指定前缀的默认缓存配置（TTL=3600s）。
func DefaultCacheConfig(prefix string) EConfigCacheConfig {
	return EConfigCacheConfig{
		Prefix: prefix,
		TTL:    DefaultCacheTTL,
	}
}

// WithDefaults 返回填充默认 TTL 后的配置副本。
func (c EConfigCacheConfig) WithDefaults() EConfigCacheConfig {
	out := c
	if out.TTL == 0 {
		out.TTL = DefaultCacheTTL
	}
	return out
}

// Validate 按契约校验缓存前缀与 TTL。
func (c EConfigCacheConfig) Validate() error {
	if c.Prefix == "" || !nonWhitespacePattern.MatchString(c.Prefix) {
		return errors.New("systemconfig: cache prefix must be non-empty without whitespace")
	}
	if c.TTL < time.Second || c.TTL > maxCacheTTL {
		return fmt.Errorf("systemconfig: cache TTL must be in [1s, %s], got %s", maxCacheTTL, c.TTL)
	}
	return nil
}

// ESystemConfigItem 表示单条系统配置项数据库模型（表名 system_config_items）。
// 同一场景的多条配置通过 GroupKey 归组，(GroupKey, FieldKey) 联合唯一。
type ESystemConfigItem struct {
	ID               int64     `gorm:"primaryKey;autoIncrement" json:"-"`
	GroupKey         string    `gorm:"type:varchar(128);not null;index;uniqueIndex:uq_syscfg_item_group_field" json:"group_key"`
	GroupTitle       string    `gorm:"type:varchar(64);not null" json:"group_title"`
	GroupDescription string    `gorm:"type:varchar(500);not null;default:''" json:"group_description"`
	GroupPurpose     string    `gorm:"type:varchar(1000);not null;default:''" json:"group_purpose"`
	GroupScene       string    `gorm:"type:varchar(1000);not null;default:''" json:"group_scene"`
	GroupImpact      string    `gorm:"type:varchar(1000);not null;default:''" json:"group_impact"`
	GroupLevel       string    `gorm:"type:varchar(32);not null;default:''" json:"group_level"`
	GroupKind        string    `gorm:"type:varchar(32);not null;default:''" json:"group_kind"`
	LevelSort        int       `gorm:"not null;default:0" json:"level_sort"`
	KindSort         int       `gorm:"not null;default:0" json:"kind_sort"`
	GroupAdvanced    bool      `gorm:"not null;default:false" json:"group_advanced"`
	GroupListed      bool      `gorm:"not null" json:"group_listed"`
	ConfirmOnSave    bool      `gorm:"not null;default:false" json:"confirm_on_save"`
	FieldKey         string    `gorm:"type:varchar(64);not null;uniqueIndex:uq_syscfg_item_group_field" json:"field_key"`
	Label            string    `gorm:"type:varchar(64);not null" json:"label"`
	Help             string    `gorm:"type:varchar(500);not null;default:''" json:"help"`
	ValueType        string    `gorm:"type:varchar(16);not null" json:"value_type"`
	ValueJSON        string    `gorm:"column:value;type:text;not null" json:"-"`
	DefaultValueJSON string    `gorm:"column:default_value;type:text;not null" json:"-"`
	MinValue         *float64  `gorm:"" json:"min_value"`
	MaxValue         *float64  `gorm:"" json:"max_value"`
	MaxLength        *int      `gorm:"" json:"max_length"`
	EnumOptionsJSON  *string   `gorm:"column:enum_options;type:text" json:"-"`
	Unit             string    `gorm:"type:varchar(32);not null;default:''" json:"unit"`
	SortOrder        int       `gorm:"not null;default:0" json:"sort_order"`
	Required         bool      `gorm:"not null" json:"required"`
	CreatedAt        time.Time `gorm:"not null" json:"created_at"`
	UpdatedAt        time.Time `gorm:"not null" json:"updated_at"`
}

// TableName 指定 GORM 表名为 system_config_items。
func (ESystemConfigItem) TableName() string {
	return "system_config_items"
}

// AutoMigrate 自动迁移 system_config_items 表结构。
func AutoMigrate(db *gorm.DB) error {
	return db.AutoMigrate(&ESystemConfigItem{})
}

// ParsedValue 按当前行的 ValueType 反序列化 ValueJSON，返回规范化标量值。
func (item ESystemConfigItem) ParsedValue() (any, error) {
	return decodeScalarJSON(item.ValueJSON, item.ValueType)
}

// ParsedDefaultValue 按当前行的 ValueType 反序列化 DefaultValueJSON。
func (item ESystemConfigItem) ParsedDefaultValue() (any, error) {
	return decodeScalarJSON(item.DefaultValueJSON, item.ValueType)
}

// ParsedEnumOptions 反序列化枚举可选值列表；未配置时返回 nil。
func (item ESystemConfigItem) ParsedEnumOptions() ([]string, error) {
	if item.EnumOptionsJSON == nil || *item.EnumOptionsJSON == "" {
		return nil, nil
	}
	var opts []string
	if err := json.Unmarshal([]byte(*item.EnumOptionsJSON), &opts); err != nil {
		return nil, fmt.Errorf("systemconfig: decode enum_options for %s.%s: %w", item.GroupKey, item.FieldKey, err)
	}
	return opts, nil
}

// LoadGroupValues 按 group_key 读取全部字段并拼装为 {field_key: value}；场景不存在时返回 (nil, nil)。
func LoadGroupValues(ctx context.Context, db *gorm.DB, groupKey string) (map[string]any, error) {
	var rows []ESystemConfigItem
	if err := db.WithContext(ctx).
		Where("group_key = ?", groupKey).
		Order("sort_order ASC").
		Find(&rows).Error; err != nil {
		return nil, err
	}
	if len(rows) == 0 {
		return nil, nil
	}
	out := make(map[string]any, len(rows))
	for _, row := range rows {
		val, err := row.ParsedValue()
		if err != nil {
			return nil, err
		}
		out[row.FieldKey] = val
	}
	return out, nil
}

// ValidateItemValue 按配置行定义的 ValueType 与边界规则校验提交值，返回规范化后的 Go 标量。
func ValidateItemValue(item ESystemConfigItem, value any) (any, error) {
	label := item.Label
	switch item.ValueType {
	case ValueTypeInt:
		iv, ok := toStrictInt64(value)
		if !ok {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须为整数", label))
		}
		if err := checkNumBounds(label, float64(iv), item); err != nil {
			return nil, err
		}
		return iv, nil

	case ValueTypeFloat:
		fv, ok := toStrictFloat64(value)
		if !ok {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须为数字", label))
		}
		if err := checkNumBounds(label, fv, item); err != nil {
			return nil, err
		}
		return fv, nil

	case ValueTypeBool:
		bv, ok := value.(bool)
		if !ok {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须为布尔值", label))
		}
		return bv, nil

	case ValueTypeEnum:
		sv, ok := value.(string)
		if !ok {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须为字符串", label))
		}
		opts, err := item.ParsedEnumOptions()
		if err != nil {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 枚举选项定义无效", label))
		}
		for _, opt := range opts {
			if sv == opt {
				return sv, nil
			}
		}
		return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须是 %v 之一", label, opts))

	case ValueTypeString:
		sv, ok := value.(string)
		if !ok {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必须为字符串", label))
		}
		if item.Required && sv == "" {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 必填", label))
		}
		if item.MaxLength != nil && utf8.RuneCountInString(sv) > *item.MaxLength {
			return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 长度不能超过 %d", label, *item.MaxLength))
		}
		return sv, nil

	default:
		return nil, eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 类型 %s 不支持", label, item.ValueType))
	}
}

func checkNumBounds(label string, number float64, item ESystemConfigItem) error {
	if item.MinValue != nil && number < *item.MinValue {
		return eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 不能小于 %g", label, *item.MinValue))
	}
	if item.MaxValue != nil && number > *item.MaxValue {
		return eapierrors.Business(CodeConfigValidationFailed, fmt.Sprintf("%s 不能大于 %g", label, *item.MaxValue))
	}
	return nil
}

func decodeScalarJSON(raw string, valueType string) (any, error) {
	dec := json.NewDecoder(bytes.NewBufferString(raw))
	dec.UseNumber()
	var v any
	if err := dec.Decode(&v); err != nil {
		return nil, err
	}
	num, isNum := v.(json.Number)
	if !isNum {
		return v, nil
	}
	if valueType == ValueTypeInt {
		if iv, err := num.Int64(); err == nil {
			return iv, nil
		}
	}
	if valueType == ValueTypeFloat {
		if fv, err := num.Float64(); err == nil {
			return fv, nil
		}
	}
	// 未指明或兜底时优先整数，否则浮点。
	if iv, err := num.Int64(); err == nil {
		return iv, nil
	}
	return num.Float64()
}

type jsonFloat64 float64

func (f jsonFloat64) MarshalJSON() ([]byte, error) {
	v := float64(f)
	if math.IsNaN(v) || math.IsInf(v, 0) {
		return nil, fmt.Errorf("systemconfig: unsupported float value %v", v)
	}
	s := strconv.FormatFloat(v, 'g', -1, 64)
	if !strings.ContainsAny(s, ".eE") {
		s += ".0"
	}
	return []byte(s), nil
}

// marshalConfigMap 序列化配置组值为 JSON，保留 float64 的小数点形态（如 1.0），
// 使缓存往返时 ValueTypeFloat 始终解码为 float64、ValueTypeInt 始终解码为 int64。
func marshalConfigMap(values map[string]any) ([]byte, error) {
	encoded := make(map[string]any, len(values))
	for k, v := range values {
		switch n := v.(type) {
		case float64:
			encoded[k] = jsonFloat64(n)
		case float32:
			encoded[k] = jsonFloat64(n)
		default:
			encoded[k] = v
		}
	}
	return json.Marshal(encoded)
}

func decodeJSONMapNormalized(raw []byte) (map[string]any, error) {
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.UseNumber()
	var m map[string]any
	if err := dec.Decode(&m); err != nil {
		return nil, err
	}
	if m == nil {
		return nil, errors.New("systemconfig: cached config json must be an object")
	}
	for k, v := range m {
		if num, ok := v.(json.Number); ok {
			if strings.ContainsAny(num.String(), ".eE") {
				if fv, err := num.Float64(); err == nil {
					m[k] = fv
				}
				continue
			}
			if iv, err := num.Int64(); err == nil {
				m[k] = iv
			} else if fv, err := num.Float64(); err == nil {
				m[k] = fv
			}
		}
	}
	return m, nil
}

func toStrictInt64(v any) (int64, bool) {
	switch n := v.(type) {
	case int:
		return int64(n), true
	case int8:
		return int64(n), true
	case int16:
		return int64(n), true
	case int32:
		return int64(n), true
	case int64:
		return n, true
	case json.Number:
		iv, err := strconv.ParseInt(n.String(), 10, 64)
		return iv, err == nil
	case float64:
		if math.IsNaN(n) || math.IsInf(n, 0) || math.Trunc(n) != n {
			return 0, false
		}
		if n < float64(math.MinInt64) || n >= float64(math.MaxInt64) {
			return 0, false
		}
		return int64(n), true
	default:
		return 0, false
	}
}

func toStrictFloat64(v any) (float64, bool) {
	switch n := v.(type) {
	case float64:
		if math.IsNaN(n) || math.IsInf(n, 0) {
			return 0, false
		}
		return n, true
	case float32:
		f := float64(n)
		if math.IsNaN(f) || math.IsInf(f, 0) {
			return 0, false
		}
		return f, true
	case int:
		return float64(n), true
	case int8:
		return float64(n), true
	case int16:
		return float64(n), true
	case int32:
		return float64(n), true
	case int64:
		return float64(n), true
	case json.Number:
		f, err := n.Float64()
		if err != nil || math.IsNaN(f) || math.IsInf(f, 0) {
			return 0, false
		}
		return f, true
	default:
		return 0, false
	}
}
