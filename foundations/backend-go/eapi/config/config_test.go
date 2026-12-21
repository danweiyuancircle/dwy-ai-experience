package config_test

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
)

type customConfig struct {
	config.EBaseConfig
	CustomKey string `env:"CUSTOM_KEY" envDefault:"default-val"`
	Workers   int    `env:"WORKERS" envDefault:"4"`
}

type validatedCustomConfig struct {
	config.EBaseConfig
	APIKey string `env:"API_KEY"`
}

func (c *validatedCustomConfig) Validate() error {
	if err := c.EBaseConfig.Validate(); err != nil {
		return err
	}
	if strings.TrimSpace(c.APIKey) == "" {
		return os.ErrInvalid
	}
	return nil
}

func TestLoadDefaultsSafeProd(t *testing.T) {
	t.Setenv("ENVIRONMENT", "")
	cfg, err := config.Load[config.EBaseConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": "prod",
	}))
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if cfg.Environment != config.EnvProd {
		t.Fatalf("expected environment %q, got %q", config.EnvProd, cfg.Environment)
	}
	if cfg.AppName != "dwy-service" {
		t.Fatalf("expected AppName dwy-service, got %q", cfg.AppName)
	}
	if cfg.Host != "0.0.0.0" {
		t.Fatalf("expected Host 0.0.0.0, got %q", cfg.Host)
	}
	if cfg.Port != 8080 {
		t.Fatalf("expected Port 8080, got %d", cfg.Port)
	}
	if cfg.LogLevel != "info" {
		t.Fatalf("expected LogLevel info, got %q", cfg.LogLevel)
	}
	if cfg.Addr() != "0.0.0.0:8080" {
		t.Fatalf("expected Addr 0.0.0.0:8080, got %q", cfg.Addr())
	}
	if cfg.IsDev() || cfg.IsTest() || !cfg.IsProd() {
		t.Fatalf("expected prod mode, got dev=%v test=%v prod=%v", cfg.IsDev(), cfg.IsTest(), cfg.IsProd())
	}
}

func TestLoadWithoutEnvironmentVarDefaultsToProd(t *testing.T) {
	// 确保在未设置 ENVIRONMENT 时，envDefault="prod" 生效。
	orig, existed := os.LookupEnv("ENVIRONMENT")
	if err := os.Unsetenv("ENVIRONMENT"); err != nil {
		t.Fatalf("unset ENVIRONMENT failed: %v", err)
	}
	t.Cleanup(func() {
		if existed {
			_ = os.Setenv("ENVIRONMENT", orig)
		}
	})

	cfg, err := config.Load[config.EBaseConfig]()
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if cfg.Environment != config.EnvProd || !cfg.IsProd() {
		t.Fatalf("expected default prod, got %q", cfg.Environment)
	}
}

func TestEnvironmentHelpersAndAddr(t *testing.T) {
	cases := []struct {
		env    string
		isDev  bool
		isTest bool
		isProd bool
	}{
		{"dev", true, false, false},
		{" DEV ", true, false, false},
		{"test", false, true, false},
		{" Test ", false, true, false},
		{"prod", false, false, true},
		{"PROD", false, false, true},
		{"", false, false, true},
		{"staging", false, false, true}, // 安全默认：非 dev 且非 test 均视为 prod
	}

	for _, tc := range cases {
		c := config.EBaseConfig{Environment: tc.env, Host: "127.0.0.1", Port: 9090}
		if c.IsDev() != tc.isDev || c.IsTest() != tc.isTest || c.IsProd() != tc.isProd {
			t.Errorf("env=%q: got dev=%v test=%v prod=%v, want dev=%v test=%v prod=%v",
				tc.env, c.IsDev(), c.IsTest(), c.IsProd(), tc.isDev, tc.isTest, tc.isProd)
		}
		if got := c.Addr(); got != "127.0.0.1:9090" {
			t.Errorf("expected Addr 127.0.0.1:9090, got %q", got)
		}
	}

	ipv6 := config.EBaseConfig{Host: "::1", Port: 8443}
	if got := ipv6.Addr(); got != "[::1]:8443" {
		t.Fatalf("expected IPv6 Addr [::1]:8443, got %q", got)
	}
}

func TestValidateNormalizationAndErrors(t *testing.T) {
	cfg, err := config.Load[config.EBaseConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": "  DeV  ",
		"PORT":        "3000",
	}))
	if err != nil {
		t.Fatalf("expected valid config, got %v", err)
	}
	if cfg.Environment != config.EnvDev {
		t.Fatalf("expected normalized env %q, got %q", config.EnvDev, cfg.Environment)
	}
	if !cfg.IsDev() || cfg.IsProd() {
		t.Fatalf("expected dev environment")
	}

	invalidEnvs := []string{"staging", "production", "   "}
	for _, envVal := range invalidEnvs {
		_, err := config.Load[config.EBaseConfig](config.WithEnvMap(map[string]string{
			"ENVIRONMENT": envVal,
		}))
		if err == nil {
			t.Errorf("expected validation error for ENVIRONMENT=%q", envVal)
		}
	}

	// 直接校验空 Environment 必须报错。
	emptyCfg := config.EBaseConfig{Environment: "", Port: 8080}
	if err := emptyCfg.Validate(); err == nil {
		t.Error("expected Validate to reject empty Environment")
	}

	// 通过环境变量传空串时，envDefault:"prod" 提供安全默认回退。
	fallbackCfg, err := config.Load[config.EBaseConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": "",
	}))
	if err != nil {
		t.Fatalf("expected envDefault fallback to prod for empty ENVIRONMENT, got %v", err)
	}
	if fallbackCfg.Environment != config.EnvProd {
		t.Fatalf("expected fallback prod, got %q", fallbackCfg.Environment)
	}

	invalidPorts := []string{"0", "-1", "65536", "99999"}
	for _, portVal := range invalidPorts {
		_, err := config.Load[config.EBaseConfig](config.WithEnvMap(map[string]string{
			"ENVIRONMENT": "dev",
			"PORT":        portVal,
		}))
		if err == nil {
			t.Errorf("expected validation error for PORT=%q", portVal)
		}
	}
}

func TestEnvFileParsingAndPriority(t *testing.T) {
	dir := t.TempDir()
	envPath := filepath.Join(dir, ".env")
	content := strings.Join([]string{
		"# 注释行",
		"   # 带缩进的注释",
		"",
		"ENVIRONMENT=dev",
		"export APP_NAME=\"quoted app\"",
		"HOST='127.0.0.1'",
		"PORT=8081 # 行内注释",
		"LOG_LEVEL=debug",
		"DATABASE_URL=postgres://user:pass#123@localhost:5432/app",
		"JWT_SECRET=\"line1\\nline2\"",
	}, "\n")
	if err := os.WriteFile(envPath, []byte(content), 0o600); err != nil {
		t.Fatalf("write .env failed: %v", err)
	}

	// OS 环境变量优先于 .env，但低于 WithEnvMap。
	t.Setenv("APP_NAME", "from-os")
	t.Setenv("LOG_LEVEL", "warn")

	cfg, err := config.Load[config.EBaseConfig](
		config.WithEnvFile(envPath),
		config.WithEnvMap(map[string]string{
			"LOG_LEVEL": "error",
		}),
	)
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if cfg.Environment != config.EnvDev {
		t.Errorf("expected env from .env=dev, got %q", cfg.Environment)
	}
	if cfg.AppName != "from-os" {
		t.Errorf("expected OS env to override .env, got %q", cfg.AppName)
	}
	if cfg.LogLevel != "error" {
		t.Errorf("expected WithEnvMap to override OS env, got %q", cfg.LogLevel)
	}
	if cfg.Host != "127.0.0.1" {
		t.Errorf("expected single-quoted host 127.0.0.1, got %q", cfg.Host)
	}
	if cfg.Port != 8081 {
		t.Errorf("expected port 8081, got %d", cfg.Port)
	}
	if cfg.DatabaseURL != "postgres://user:pass#123@localhost:5432/app" {
		t.Errorf("expected hash inside URL value preserved, got %q", cfg.DatabaseURL)
	}
	if cfg.JWTSecret != "line1\nline2" {
		t.Errorf("expected escaped newline in double-quoted value, got %q", cfg.JWTSecret)
	}
}

func TestWithEnvFileMissingIsIgnored(t *testing.T) {
	missing := filepath.Join(t.TempDir(), "does-not-exist.env")
	cfg, err := config.Load[config.EBaseConfig](
		config.WithEnvFile(missing),
		config.WithEnvMap(map[string]string{
			"ENVIRONMENT": "test",
		}),
	)
	if err != nil {
		t.Fatalf("missing .env should be ignored, got %v", err)
	}
	if !cfg.IsTest() {
		t.Fatalf("expected test environment, got %q", cfg.Environment)
	}
}

func TestWithEnvFileSyntaxError(t *testing.T) {
	cases := []struct {
		name    string
		content string
	}{
		{"missing equals", "INVALID_LINE_WITHOUT_EQUALS\n"},
		{"empty key", "=value\n"},
		{"unclosed double quote", "APP_NAME=\"unclosed\n"},
		{"unclosed single quote", "APP_NAME='unclosed\n"},
		{"trailing after double quote", "JWT_SECRET=\"abc\"TOP_SECRET_TAIL\n"},
		{"trailing after single quote", "JWT_SECRET='abc'TOP_SECRET_TAIL\n"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			p := filepath.Join(t.TempDir(), ".env")
			if err := os.WriteFile(p, []byte(tc.content), 0o600); err != nil {
				t.Fatalf("write failed: %v", err)
			}
			_, err := config.Load[config.EBaseConfig](config.WithEnvFile(p))
			if err == nil {
				t.Fatalf("expected syntax error for %s", tc.name)
			}
			if strings.Contains(err.Error(), "TOP_SECRET_TAIL") {
				t.Fatalf("syntax error leaked secret value: %v", err)
			}
		})
	}
}

func TestEmbeddedBaseConfigAutoValidation(t *testing.T) {
	cfg, err := config.Load[customConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": " TEST ",
		"CUSTOM_KEY":  "hello",
		"WORKERS":     "8",
	}))
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if cfg.Environment != config.EnvTest {
		t.Errorf("expected promoted Validate to normalize environment, got %q", cfg.Environment)
	}
	if cfg.CustomKey != "hello" || cfg.Workers != 8 {
		t.Errorf("unexpected custom fields: %+v", cfg)
	}

	// 内嵌 EBaseConfig 应自动触发端口校验失败。
	_, err = config.Load[customConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": "dev",
		"PORT":        "70000",
	}))
	if err == nil {
		t.Fatal("expected embedded EBaseConfig Validate to reject invalid port")
	}

	// 自定义 EValidator 校验应生效。
	_, err = config.Load[validatedCustomConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT": "dev",
	}))
	if err == nil {
		t.Fatal("expected custom Validate to reject missing API_KEY")
	}
}
