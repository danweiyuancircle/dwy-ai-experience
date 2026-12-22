package notify

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/url"
	"regexp"
	"strings"
)

var (
	discordWebhookIDRe    = regexp.MustCompile(`^[0-9]+$`)
	discordWebhookTokenRe = regexp.MustCompile(`^[A-Za-z0-9_-]+$`)
	discordMessageIDRe    = regexp.MustCompile(`^[0-9]{1,128}$`)
)

type discordSender struct {
	endpoint   string
	appearance ENotificationAppearance
}

func tryParseDiscordSender(rawURL string, allowInsecureHTTP bool) (targetSender, bool, error) {
	u, err := url.Parse(rawURL)
	if err != nil {
		return nil, false, nil
	}
	host := strings.ToLower(u.Hostname())
	isDiscordHost := host == "discord.com" || host == "discordapp.com"
	isTestDiscord := allowInsecureHTTP && (u.Scheme == "http" || u.Scheme == "https") && strings.Contains(u.Path, "/webhooks/")

	if u.Scheme == "discord" {
		// 支持兼容格式 discord://[username@]webhook_id/token
		webhookID := u.Hostname()
		token := strings.TrimPrefix(u.Path, "/")
		if !discordWebhookIDRe.MatchString(webhookID) || !discordWebhookTokenRe.MatchString(token) {
			return nil, true, errors.New("invalid_target")
		}
		var app ENotificationAppearance
		if u.User != nil && u.User.Username() != "" {
			name := u.User.Username()
			app.Username = &name
			if err := app.Validate(); err != nil {
				return nil, true, errors.New("invalid_target")
			}
		}
		endpoint := "https://discord.com/api/webhooks/" + webhookID + "/" + token + "?wait=true"
		return &discordSender{endpoint: endpoint, appearance: app}, true, nil
	}

	if !isDiscordHost && !isTestDiscord {
		return nil, false, nil
	}
	if isDiscordHost && (u.Scheme != "https" || u.User != nil) {
		return nil, true, errors.New("invalid_target")
	}

	parts := strings.Split(strings.Trim(u.Path, "/"), "/")
	// 允许 /api/webhooks/<id>/<token> 或 /api/v10/webhooks/<id>/<token>
	var webhookID, token string
	switch {
	case len(parts) == 4 && parts[0] == "api" && parts[1] == "webhooks":
		webhookID, token = parts[2], parts[3]
	case len(parts) == 5 && parts[0] == "api" && parts[1] == "v10" && parts[2] == "webhooks":
		webhookID, token = parts[3], parts[4]
	default:
		return nil, true, errors.New("invalid_target")
	}
	if !discordWebhookIDRe.MatchString(webhookID) || !discordWebhookTokenRe.MatchString(token) {
		return nil, true, errors.New("invalid_target")
	}

	q := u.Query()
	q.Set("wait", "true")
	u.RawQuery = q.Encode()
	u.Fragment = ""
	return &discordSender{endpoint: u.String()}, true, nil
}

func (d *discordSender) defaultAppearance() ENotificationAppearance {
	return d.appearance
}

func (d *discordSender) send(ctx context.Context, client *http.Client, body, title string, appearance ENotificationAppearance) ENotificationDelivery {
	content := body
	if title != "" {
		content = title + "\n" + body
	}
	payload := map[string]any{
		"content":          content,
		"allowed_mentions": map[string]any{"parse": []string{}},
		// flags |= 4 (SUPPRESS_EMBEDS) 禁止自动展开外链预览，避免信息泄露或误导。
		"flags": 4,
	}
	if appearance.Username != nil {
		payload["username"] = *appearance.Username
	}
	if appearance.AvatarURL != nil {
		payload["avatar_url"] = *appearance.AvatarURL
	}

	respBody, failure := postJSONSafe(ctx, client, d.endpoint, payload)
	if failure != nil {
		return *failure
	}

	var parsed struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(respBody, &parsed); err != nil || !discordMessageIDRe.MatchString(parsed.ID) {
		return ENotificationDelivery{Success: false, ErrorCode: "invalid_response"}
	}
	return ENotificationDelivery{Success: true, MessageID: parsed.ID}
}
