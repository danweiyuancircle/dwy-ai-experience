package emailprovider

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/mail"
	"net/url"
	"strings"

	"github.com/resend/resend-go/v4"
)

// EResendEmailProvider 基于 github.com/resend/resend-go/v4 实现验证码与通知邮件投递。
type EResendEmailProvider struct {
	*EEmailProviderBase
	client    *resend.Client
	from      string
	subjectZH string
	subjectEN string
	logger    *slog.Logger
}

// NewResendEmailProvider 构造基于 Resend SDK 的邮件通道实例。
// APIKey 与 FromEmail 为必填；支持通过 Resend.BaseURL 与 Resend.HTTPClient 覆盖传输以便测试。
func NewResendEmailProvider(settings EEmailSettings) (*EResendEmailProvider, error) {
	cfg, err := settings.normalized()
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(cfg.Resend.APIKey) == "" {
		return nil, errors.New("emailprovider: resend api_key is required")
	}
	if strings.TrimSpace(cfg.Resend.FromEmail) == "" {
		return nil, errors.New("emailprovider: resend from_email is required")
	}

	var client *resend.Client
	if cfg.Resend.HTTPClient != nil {
		client = resend.NewCustomClient(cfg.Resend.HTTPClient, cfg.Resend.APIKey)
	} else {
		client = resend.NewClient(cfg.Resend.APIKey)
	}
	if strings.TrimSpace(cfg.Resend.BaseURL) != "" {
		base, err := url.Parse(strings.TrimRight(cfg.Resend.BaseURL, "/") + "/")
		if err != nil {
			return nil, fmt.Errorf("emailprovider: invalid resend base_url: %w", err)
		}
		client.BaseURL = base
	}

	from := (&mail.Address{
		Name:    cfg.BrandName,
		Address: strings.TrimSpace(cfg.Resend.FromEmail),
	}).String()

	p := &EResendEmailProvider{
		client:    client,
		from:      from,
		subjectZH: cfg.Resend.Subject,
		subjectEN: cfg.Resend.SubjectEN,
		logger:    slog.Default(),
	}
	base, err := NewEmailProviderBase(cfg, p.sendCodeViaResend)
	if err != nil {
		return nil, err
	}
	p.EEmailProviderBase = base
	return p, nil
}

// SendNotice 向已验证的邮箱发送纯文本通知，不读写验证码。
func (p *EResendEmailProvider) SendNotice(ctx context.Context, target, subject, text string) (bool, error) {
	return p.deliver(ctx, &resend.SendEmailRequest{
		From:    p.from,
		To:      []string{strings.TrimSpace(target)},
		Subject: subject,
		Text:    text,
	})
}

func (p *EResendEmailProvider) sendCodeViaResend(ctx context.Context, target, code, language string) (bool, error) {
	subject := p.subjectEN
	if language == "zh" {
		subject = p.subjectZH
	}
	return p.deliver(ctx, &resend.SendEmailRequest{
		From:    p.from,
		To:      []string{target},
		Subject: subject,
		Html:    p.RenderCodeHTML(code, language),
		Text:    p.RenderCodeText(code, language),
	})
}

func (p *EResendEmailProvider) deliver(ctx context.Context, params *resend.SendEmailRequest) (bool, error) {
	resp, err := p.client.Emails.SendWithContext(ctx, params)
	if err != nil {
		p.logger.Error("resend email delivery failed", "error_type", fmt.Sprintf("%T", err))
		return false, nil
	}
	p.logger.Info("resend email sent", "message_id", resp.Id)
	return true, nil
}

func buildResendProvider(settings EEmailSettings) (EmailProvider, error) {
	return NewResendEmailProvider(settings)
}
