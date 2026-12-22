package apikey

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/netip"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"
)

type queryPair struct {
	key   string
	value string
}

// NonceWindowSeconds 返回覆盖双向时间戳容差窗口的 Nonce 去重 TTL（秒）。
func NonceWindowSeconds(timestampTolerance int) int {
	return 2*timestampTolerance + 1
}

// NormalizeQuery 将原始 URL query 字符串按 (key, value) 字典序排序并重新 URL 编码，保留空值参数。
func NormalizeQuery(rawQuery string) string {
	if rawQuery == "" {
		return ""
	}
	parts := strings.Split(rawQuery, "&")
	pairs := make([]queryPair, 0, len(parts))
	for _, part := range parts {
		if part == "" {
			continue
		}
		rawKey, rawVal, _ := strings.Cut(part, "=")
		key, err := url.QueryUnescape(rawKey)
		if err != nil {
			key = rawKey
		}
		val, err := url.QueryUnescape(rawVal)
		if err != nil {
			val = rawVal
		}
		pairs = append(pairs, queryPair{key: key, value: val})
	}
	if len(pairs) == 0 {
		return ""
	}
	slices.SortFunc(pairs, func(a, b queryPair) int {
		if cmp := strings.Compare(a.key, b.key); cmp != 0 {
			return cmp
		}
		return strings.Compare(a.value, b.value)
	})

	var b strings.Builder
	for i, p := range pairs {
		if i > 0 {
			b.WriteByte('&')
		}
		b.WriteString(url.QueryEscape(p.key))
		b.WriteByte('=')
		b.WriteString(url.QueryEscape(p.value))
	}
	return b.String()
}

// SignRequest 按统一规范计算 HMAC-SHA256 请求签名（64 位小写十六进制）。
// 签名原文格式："{METHOD}\n{path}\n{query}\n{timestamp}\n{nonce}\n{body_sha256_or_empty}"。
func SignRequest(signSecret, method, path, query, timestamp, nonce string, body []byte) string {
	bodyHash := ""
	if len(body) > 0 {
		sum := sha256.Sum256(body)
		bodyHash = hex.EncodeToString(sum[:])
	}
	payload := strings.ToUpper(method) + "\n" + path + "\n" + query + "\n" + timestamp + "\n" + nonce + "\n" + bodyHash
	mac := hmac.New(sha256.New, []byte(signSecret))
	mac.Write([]byte(payload))
	return hex.EncodeToString(mac.Sum(nil))
}

// VerifySignature 校验请求时间戳窗口与 HMAC-SHA256 签名，使用常量时间比较防止时序侧信道。
func VerifySignature(
	signSecret, method, path, query, timestamp, nonce string,
	body []byte,
	signature string,
	timestampTolerance int,
) bool {
	return verifySignatureAt(signSecret, method, path, query, timestamp, nonce, body, signature, timestampTolerance, time.Now().Unix())
}

func verifyTimestampAt(timestamp string, timestampTolerance int, nowUnix int64) bool {
	if timestampTolerance < 0 {
		return false
	}
	ts, err := strconv.ParseInt(timestamp, 10, 64)
	if err != nil {
		return false
	}
	diff := nowUnix - ts
	if diff < 0 {
		diff = -diff
	}
	return diff <= int64(timestampTolerance)
}

func verifySignatureAt(
	signSecret, method, path, query, timestamp, nonce string,
	body []byte,
	signature string,
	timestampTolerance int,
	nowUnix int64,
) bool {
	if !verifyTimestampAt(timestamp, timestampTolerance, nowUnix) {
		return false
	}
	expected := SignRequest(signSecret, method, path, query, timestamp, nonce, body)
	return hmac.Equal([]byte(expected), []byte(signature))
}

// IPInWhitelist 校验来源 IP 是否命中 JSON CIDR 白名单（支持 IPv4、IPv6 及 IPv4-mapped IPv6）。
// 空白名单（nil 或空串）视为不限并放行；损坏 JSON、空数组、非数组或非法 IP 一律保守拒绝返回 false。
func IPInWhitelist(ip string, whitelistJSON *string) bool {
	if whitelistJSON == nil || *whitelistJSON == "" {
		return true
	}
	var entries []any
	if err := json.Unmarshal([]byte(*whitelistJSON), &entries); err != nil || len(entries) == 0 {
		return false
	}
	if ip == "" {
		return false
	}
	addr, err := netip.ParseAddr(ip)
	if err != nil {
		return false
	}
	addr = addr.Unmap()
	for _, raw := range entries {
		cidr, ok := raw.(string)
		if !ok || cidr == "" {
			continue
		}
		if prefix, err := netip.ParsePrefix(cidr); err == nil {
			if prefix.Addr().Is4In6() && prefix.Bits() >= 96 {
				prefix = netip.PrefixFrom(prefix.Addr().Unmap(), prefix.Bits()-96)
			}
			if prefix.Masked().Contains(addr) {
				return true
			}
			continue
		}
		if single, err := netip.ParseAddr(cidr); err == nil {
			if single.Unmap() == addr {
				return true
			}
		}
	}
	return false
}

// MaskSignSecret 返回签名密钥的展示掩码（"••••" + 后 4 位；不足 4 位时仅返回 "••••"）。
func MaskSignSecret(signSecret string) string {
	if len(signSecret) >= 4 {
		return "••••" + signSecret[len(signSecret)-4:]
	}
	return "••••"
}
