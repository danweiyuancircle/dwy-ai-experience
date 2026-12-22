package notify

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/url"
	"strings"
)

type wecomSender struct {
	endpoint string
}

func tryParseWeComSender(rawURL string, allowInsecureHTTP bool) (targetSender, bool, error) {
	u, err := url.Parse(rawURL)
	if err != nil {
		return nil, false, nil
	}
	host := strings.ToLower(u.Hostname())
	isWeComHost := host == "qyapi.weixin.qq.com"
	isTestWeCom := allowInsecureHTTP && (u.Scheme == "http" || u.Scheme == "https") && u.Path == "/cgi-bin/webhook/send"

	if !isWeComHost && !isTestWeCom {
		return nil, false, nil
	}
	if isWeComHost && (u.Scheme != "https" || u.User != nil || u.Path != "/cgi-bin/webhook/send") {
		return nil, true, errors.New("invalid_target")
	}
	if strings.TrimSpace(u.Query().Get("key")) == "" {
		return nil, true, errors.New("invalid_target")
	}
	u.Fragment = ""
	return &wecomSender{endpoint: u.String()}, true, nil
}

func (w *wecomSender) defaultAppearance() ENotificationAppearance {
	return ENotificationAppearance{}
}

func (w *wecomSender) send(ctx context.Context, client *http.Client, body, title string, _ ENotificationAppearance) ENotificationDelivery {
	content := body
	if title != "" {
		content = title + "\r\n" + body
	}
	payload := map[string]any{
		"msgtype": "text",
		"text": map[string]any{
			"content": content,
		},
	}
	respBody, failure := postJSONSafe(ctx, client, w.endpoint, payload)
	if failure != nil {
		return *failure
	}

	var parsed map[string]any
	if err := json.Unmarshal(respBody, &parsed); err != nil {
		return ENotificationDelivery{Success: false, ErrorCode: "provider_error"}
	}
	codeRaw, exists := parsed["errcode"]
	codeNum, ok := codeRaw.(float64)
	if !exists || !ok || codeNum != 0 {
		return ENotificationDelivery{Success: false, ErrorCode: "provider_error"}
	}
	return ENotificationDelivery{Success: true}
}
