package email

import (
	"strings"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

// CodeEmailDomainNotAllowed 表示邮箱域名不在允许的常用个人邮箱白名单内。
const CodeEmailDomainNotAllowed = "EMAIL_DOMAIN_NOT_ALLOWED"

// GmailDomains 包含共享同一收件箱折叠规则的 Gmail 域名。
var GmailDomains = map[string]struct{}{
	"gmail.com":      {},
	"googlemail.com": {},
}

// CommonEmailDomains 包含允许注册的 33 个常见个人邮箱域名（严格精确匹配，不匹配子域名）。
var CommonEmailDomains = map[string]struct{}{
	// 国内常见邮箱
	"qq.com":       {},
	"foxmail.com":  {},
	"vip.qq.com":   {},
	"163.com":      {},
	"126.com":      {},
	"yeah.net":     {},
	"vip.163.com":  {},
	"vip.126.com":  {},
	"188.com":      {},
	"sina.com":     {},
	"sina.cn":      {},
	"vip.sina.com": {},
	"sohu.com":     {},
	"139.com":      {},
	"189.cn":       {},
	"21cn.com":     {},
	"aliyun.com":   {},
	"tom.com":      {},
	"263.net":      {},
	// 国际常见邮箱
	"gmail.com":      {},
	"googlemail.com": {},
	"outlook.com":    {},
	"hotmail.com":    {},
	"live.com":       {},
	"live.cn":        {},
	"msn.com":        {},
	"icloud.com":     {},
	"me.com":         {},
	"mac.com":        {},
	"proton.me":      {},
	"protonmail.com": {},
	"yahoo.com":      {},
	"ymail.com":      {},
}

// EDomainPolicy 控制常用邮箱域名白名单的扩展放行规则。
type EDomainPolicy struct {
	ExtraAllow []string
	AllowEdu   bool
	AllowEduCN bool
}

// DefaultDomainPolicy 返回默认白名单策略（允许 .edu 与 .edu.cn 教育域名）。
func DefaultDomainPolicy() EDomainPolicy {
	return EDomainPolicy{
		AllowEdu:   true,
		AllowEduCN: true,
	}
}

// Canonicalize 规范化邮箱地址：裁剪空白并转小写；对 Gmail/Googlemail 截断首个 '+' 及之后内容、
// 移除本地部分全部 '.' 并将域名归一化为 gmail.com。不含 '@' 时直接返回裁剪小写结果。
func Canonicalize(raw string) string {
	trimmed := strings.ToLower(strings.TrimSpace(raw))
	idx := strings.LastIndexByte(trimmed, '@')
	if idx < 0 {
		return trimmed
	}
	local := trimmed[:idx]
	domain := trimmed[idx+1:]
	if _, ok := GmailDomains[domain]; ok {
		if plus := strings.IndexByte(local, '+'); plus >= 0 {
			local = local[:plus]
		}
		local = strings.ReplaceAll(local, ".", "")
		domain = "gmail.com"
	}
	return local + "@" + domain
}

// IsFoldedAlias 判断邮箱是否经过 Gmail 点号/加号/googlemail 折叠；仅大小写或空白差异返回 false。
func IsFoldedAlias(raw string) bool {
	return Canonicalize(raw) != strings.ToLower(strings.TrimSpace(raw))
}

// IsCommonDomain 判断邮箱域名是否符合常见个人邮箱白名单与 policy 配置。
func IsCommonDomain(raw string, policy EDomainPolicy) bool {
	canon := Canonicalize(raw)
	idx := strings.LastIndexByte(canon, '@')
	if idx <= 0 || idx == len(canon)-1 || strings.IndexByte(canon, '@') != idx {
		return false
	}
	domain := canon[idx+1:]
	if _, ok := CommonEmailDomains[domain]; ok {
		return true
	}
	for _, entry := range policy.ExtraAllow {
		norm := strings.ToLower(strings.TrimSpace(entry))
		if norm == "" {
			continue
		}
		if at := strings.LastIndexByte(norm, '@'); at >= 0 {
			norm = norm[at+1:]
		}
		if norm != "" && domain == norm {
			return true
		}
	}
	if policy.AllowEdu && (domain == "edu" || strings.HasSuffix(domain, ".edu")) {
		return true
	}
	if policy.AllowEduCN && (domain == "edu.cn" || strings.HasSuffix(domain, ".edu.cn")) {
		return true
	}
	return false
}

// RequireCommonDomain 校验邮箱域名是否在白名单内；通过返回规范化邮箱，
// 拒绝返回 422 EError(EMAIL_DOMAIN_NOT_ALLOWED) 且不回显用户输入或域名。
func RequireCommonDomain(raw string, policy EDomainPolicy) (string, error) {
	if !IsCommonDomain(raw, policy) {
		return "", eapierrors.Business(CodeEmailDomainNotAllowed, "请使用常用邮箱注册")
	}
	return Canonicalize(raw), nil
}
