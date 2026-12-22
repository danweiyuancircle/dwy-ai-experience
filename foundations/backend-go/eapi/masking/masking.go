package masking

import (
	"regexp"
	"strings"
)

var (
	phoneRe    = regexp.MustCompile(`^\d{11}$`)
	emailRe    = regexp.MustCompile(`^([^@]+)@([^@]+)$`)
	idCardRe   = regexp.MustCompile(`^\d{17}[\dXx]$`)
	bankCardRe = regexp.MustCompile(`^\d{13,19}$`)
	ipv4Re     = regexp.MustCompile(`^(\d{1,3}\.\d{1,3}\.\d{1,3})\.\d{1,3}$`)
	addressRe  = regexp.MustCompile(`^(.*(?:省|自治区|市|区|县|镇|旗))`)
)

// MaskPhone 脱敏 11 位手机号，保留前 3 后 4 位；格式不匹配或为空时原样返回。
func MaskPhone(value string) string {
	if !phoneRe.MatchString(value) {
		return value
	}
	return value[:3] + "****" + value[7:]
}

// MaskEmail 脱敏邮箱，本地部分保留首尾各 1 个 Unicode 字符并用 *** 连接，域名原样；
// 不满足邮箱形态或本地部分少于 2 个字符时原样返回。
func MaskEmail(value string) string {
	matches := emailRe.FindStringSubmatch(value)
	if len(matches) != 3 {
		return value
	}
	local := []rune(matches[1])
	if len(local) < 2 {
		return value
	}
	return string(local[0]) + "***" + string(local[len(local)-1]) + "@" + matches[2]
}

// MaskIDCard 脱敏 18 位身份证号，保留前 3 后 4 位；格式不匹配或为空时原样返回。
func MaskIDCard(value string) string {
	if !idCardRe.MatchString(value) {
		return value
	}
	return value[:3] + "***********" + value[14:]
}

// MaskBankCard 脱敏 13~19 位银行卡号，保留前 4 后 4 位；格式不匹配或为空时原样返回。
func MaskBankCard(value string) string {
	if !bankCardRe.MatchString(value) {
		return value
	}
	return value[:4] + strings.Repeat("*", len(value)-8) + value[len(value)-4:]
}

// MaskName 脱敏姓名（按 Unicode 码点切片）：<=1 字原样，2 字保留首字，>=3 字保留首尾。
func MaskName(value string) string {
	runes := []rune(value)
	switch len(runes) {
	case 0, 1:
		return value
	case 2:
		return string(runes[0]) + "*"
	default:
		return string(runes[0]) + strings.Repeat("*", len(runes)-2) + string(runes[len(runes)-1])
	}
}

// MaskAddress 脱敏地址，贪婪保留到最后一个省/自治区/市/区/县/镇/旗并追加 ****；
// 未匹配行政区后缀时，长度 <=6 原样返回，否则保留前 6 个字符并追加 ****。
func MaskAddress(value string) string {
	if value == "" {
		return value
	}
	if matches := addressRe.FindStringSubmatch(value); len(matches) == 2 {
		return matches[1] + "****"
	}
	runes := []rune(value)
	if len(runes) <= 6 {
		return value
	}
	return string(runes[:6]) + "****"
}

// MaskIP 脱敏 IPv4 地址，保留前三段并将末段替换为 *；非 IPv4 格式时原样返回。
func MaskIP(value string) string {
	matches := ipv4Re.FindStringSubmatch(value)
	if len(matches) != 2 {
		return value
	}
	return matches[1] + ".*"
}

// MaskLicensePlate 脱敏车牌号，保留前 2 个字符与末位字符并用 *** 连接；少于 7 个字符时原样返回。
func MaskLicensePlate(value string) string {
	runes := []rune(value)
	if len(runes) < 7 {
		return value
	}
	return string(runes[:2]) + "***" + string(runes[len(runes)-1])
}

// MaskText 通用文本脱敏，按 Unicode 码点保留前 start 与后 end 个字符，中间以 maskChar 填充。
// maskChar 为空时默认使用 "*"；空串、负数参数或 start+end>=len(runes) 时原样返回。
func MaskText(text string, start, end int, maskChar string) string {
	if text == "" || start < 0 || end < 0 {
		return text
	}
	runes := []rune(text)
	if start+end >= len(runes) {
		return text
	}
	if maskChar == "" {
		maskChar = "*"
	}
	middle := strings.Repeat(maskChar, len(runes)-start-end)
	if end > 0 {
		return string(runes[:start]) + middle + string(runes[len(runes)-end:])
	}
	return string(runes[:start]) + middle
}
