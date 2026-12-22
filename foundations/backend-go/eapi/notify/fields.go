package notify

import (
	"errors"
	"strings"
	"unicode"
	"unicode/utf8"
)

const (
	maxNotificationFields = 8
	omittedMarker         = "[已省略]"
)

// ENotificationField 表示单行公开展示字段（禁止控制字符、格式字符及行/段分隔符）。
type ENotificationField struct {
	Label string
	Value string
}

// Validate 校验单行展示字段的长度和字符集约束。
func (f ENotificationField) Validate() error {
	if err := validateSingleLineText(f.Label, 32); err != nil {
		return err
	}
	return validateSingleLineText(f.Value, 256)
}

func validateSingleLineText(s string, maxRunes int) error {
	if !utf8.ValidString(s) {
		return errors.New("invalid_notification_field")
	}
	n := utf8.RuneCountInString(s)
	if n < 1 || n > maxRunes || strings.TrimSpace(s) == "" {
		return errors.New("invalid_notification_field")
	}
	for _, r := range s {
		if isDisallowedFieldRune(r) {
			return errors.New("invalid_notification_field")
		}
	}
	return nil
}

func isDisallowedFieldRune(r rune) bool {
	if unicode.In(r, unicode.Cc, unicode.Cf, unicode.Cs, unicode.Zl, unicode.Zp) {
		return true
	}
	return false
}

// RenderNotificationFields 按输入顺序渲染最多 8 个展示字段，确保 UTF-8 总字节数不超过 maxBytes。
// 仅截短字段值并附加省略号“…”；放不下的后续字段标为“[已省略]”。预算不足时返回空串。
func RenderNotificationFields(fields []ENotificationField, maxBytes int) (string, error) {
	if len(fields) > maxNotificationFields {
		return "", errors.New("invalid_notification_fields")
	}
	for _, f := range fields {
		if err := f.Validate(); err != nil {
			return "", err
		}
	}
	if maxBytes <= 0 || len(fields) == 0 {
		return "", nil
	}

	lines := make([]string, len(fields))
	for i, f := range fields {
		lines[i] = f.Label + "：" + f.Value
	}
	full := strings.Join(lines, "\n")
	if len(full) <= maxBytes {
		return full, nil
	}

	omittedBytes := len(omittedMarker)
	ellipsisBytes := len("…") // 3 bytes in UTF-8
	rendered := make([]string, 0, len(fields))
	remaining := maxBytes

	for idx, f := range fields {
		line := lines[idx]
		separator := 0
		if len(rendered) > 0 {
			separator = 1
		}
		hasMore := idx < len(fields)-1
		reserve := 0
		if hasMore {
			reserve = omittedBytes + 1
		}
		if separator+len(line)+reserve <= remaining {
			rendered = append(rendered, line)
			remaining -= separator + len(line)
			continue
		}

		prefix := f.Label + "："
		valueBudget := remaining - separator - len(prefix) - ellipsisBytes - reserve
		if valueBudget >= 0 {
			truncated := truncateUTF8Bytes(f.Value, valueBudget)
			rendered = append(rendered, prefix+truncated+"…")
			if hasMore {
				rendered = append(rendered, omittedMarker)
			}
		} else if separator+omittedBytes <= remaining {
			rendered = append(rendered, omittedMarker)
		}
		break
	}
	return strings.Join(rendered, "\n"), nil
}

func truncateUTF8Bytes(s string, maxBytes int) string {
	if maxBytes <= 0 {
		return ""
	}
	if len(s) <= maxBytes {
		return s
	}
	cut := 0
	for i := range s {
		if i > maxBytes {
			break
		}
		cut = i
	}
	return s[:cut]
}
