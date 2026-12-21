package config

import (
	"bufio"
	"errors"
	"fmt"
	"net"
	"os"
	"strconv"
	"strings"

	"github.com/caarlos0/env/v11"
)

const (
	// EnvDev 表示本地开发运行环境。
	EnvDev = "dev"
	// EnvTest 表示自动化测试运行环境。
	EnvTest = "test"
	// EnvProd 表示生产运行环境（安全默认值）。
	EnvProd = "prod"
)

// EBaseConfig 定义服务通用的基础环境变量配置，业务配置结构体可直接内嵌以复用字段与校验逻辑。
type EBaseConfig struct {
	Environment string `env:"ENVIRONMENT" envDefault:"prod"`
	AppName     string `env:"APP_NAME" envDefault:"dwy-service"`
	Host        string `env:"HOST" envDefault:"0.0.0.0"`
	Port        int    `env:"PORT" envDefault:"8080"`
	LogLevel    string `env:"LOG_LEVEL" envDefault:"info"`
	LogFile     string `env:"LOG_FILE" envDefault:""`
	DatabaseURL string `env:"DATABASE_URL" envDefault:""`
	RedisURL    string `env:"REDIS_URL" envDefault:""`
	JWTSecret   string `env:"JWT_SECRET" envDefault:""`
}

// IsDev 报告当前配置是否为开发环境。
func (c EBaseConfig) IsDev() bool {
	return strings.ToLower(strings.TrimSpace(c.Environment)) == EnvDev
}

// IsTest 报告当前配置是否为测试环境。
func (c EBaseConfig) IsTest() bool {
	return strings.ToLower(strings.TrimSpace(c.Environment)) == EnvTest
}

// IsProd 报告当前配置是否按生产环境处理；出于安全默认，非 dev 且非 test 一律视为生产环境。
func (c EBaseConfig) IsProd() bool {
	return !c.IsDev() && !c.IsTest()
}

// Addr 返回适用于 net.Listen 与 http.Server 的 host:port 地址，自动处理 IPv6 方括号格式。
func (c EBaseConfig) Addr() string {
	return net.JoinHostPort(c.Host, strconv.Itoa(c.Port))
}

// Validate 归一化 Environment 为小写并校验取值范围（dev/test/prod）与端口区间（1..65535）。
func (c *EBaseConfig) Validate() error {
	c.Environment = strings.ToLower(strings.TrimSpace(c.Environment))
	switch c.Environment {
	case EnvDev, EnvTest, EnvProd:
	default:
		return fmt.Errorf("invalid ENVIRONMENT %q: must be one of %s, %s, %s", c.Environment, EnvDev, EnvTest, EnvProd)
	}
	if c.Port < 1 || c.Port > 65535 {
		return fmt.Errorf("invalid PORT %d: must be between 1 and 65535", c.Port)
	}
	return nil
}

// EValidator 表示支持自校验的配置类型；Load 在环境变量解析完成后会自动调用该方法。
type EValidator interface {
	Validate() error
}

type loadOptions struct {
	envFiles []string
	envMaps  []map[string]string
}

// LoadOption 用于配置 Load 的环境变量来源。
type LoadOption func(*loadOptions)

// WithEnvFile 指定可选的 .env 文件路径；文件不存在时静默忽略，存在语法错误时返回错误。
// .env 中的键值优先级最低，不会覆盖已有进程环境变量或 WithEnvMap 显式传入的值。
func WithEnvFile(path string) LoadOption {
	return func(o *loadOptions) {
		if strings.TrimSpace(path) != "" {
			o.envFiles = append(o.envFiles, path)
		}
	}
}

// WithEnvMap 显式注入覆盖键值，优先级高于进程环境变量与 .env 文件，适用于单测隔离与动态覆盖。
func WithEnvMap(m map[string]string) LoadOption {
	return func(o *loadOptions) {
		if m != nil {
			o.envMaps = append(o.envMaps, m)
		}
	}
}

// Load 按 WithEnvMap > os.Environ() > .env 的优先级合并环境变量并解析到结构体 T。
// 若 &T 实现了 EValidator（包含内嵌 EBaseConfig 的结构体），会在返回前自动执行校验。
func Load[T any](opts ...LoadOption) (T, error) {
	var zero T
	var lo loadOptions
	for _, opt := range opts {
		if opt != nil {
			opt(&lo)
		}
	}

	merged := make(map[string]string)
	for _, path := range lo.envFiles {
		fileVars, err := parseEnvFile(path)
		if err != nil {
			return zero, err
		}
		for k, v := range fileVars {
			merged[k] = v
		}
	}

	for _, kv := range os.Environ() {
		if k, v, ok := strings.Cut(kv, "="); ok {
			merged[k] = v
		}
	}

	for _, m := range lo.envMaps {
		for k, v := range m {
			merged[k] = v
		}
	}

	var cfg T
	if err := env.ParseWithOptions(&cfg, env.Options{Environment: merged}); err != nil {
		return zero, err
	}

	if v, ok := any(&cfg).(EValidator); ok {
		if err := v.Validate(); err != nil {
			return zero, err
		}
	}

	return cfg, nil
}

func parseEnvFile(path string) (map[string]string, error) {
	f, err := os.Open(path)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return nil, nil
		}
		return nil, fmt.Errorf("open env file %q: %w", path, err)
	}
	defer f.Close()

	result := make(map[string]string)
	scanner := bufio.NewScanner(f)
	lineNum := 0
	for scanner.Scan() {
		lineNum++
		line := scanner.Text()
		if lineNum == 1 {
			line = strings.TrimPrefix(line, "\uFEFF")
		}
		trimmed := strings.TrimSpace(line)
		if trimmed == "" || strings.HasPrefix(trimmed, "#") {
			continue
		}
		if strings.HasPrefix(trimmed, "export ") || strings.HasPrefix(trimmed, "export\t") {
			trimmed = strings.TrimSpace(trimmed[len("export"):])
		}

		rawKey, rawVal, ok := strings.Cut(trimmed, "=")
		if !ok {
			return nil, fmt.Errorf("parse env file %q line %d: missing '='", path, lineNum)
		}
		key := strings.TrimSpace(rawKey)
		if key == "" {
			return nil, fmt.Errorf("parse env file %q line %d: empty key", path, lineNum)
		}

		val, err := parseEnvValue(rawVal)
		if err != nil {
			return nil, fmt.Errorf("parse env file %q line %d: %w", path, lineNum, err)
		}
		result[key] = val
	}
	if err := scanner.Err(); err != nil {
		return nil, fmt.Errorf("read env file %q: %w", path, err)
	}
	return result, nil
}

func parseEnvValue(raw string) (string, error) {
	v := strings.TrimSpace(raw)
	if v == "" {
		return "", nil
	}

	switch v[0] {
	case '"':
		return parseDoubleQuoted(v[1:])
	case '\'':
		return parseSingleQuoted(v[1:])
	default:
		return stripInlineComment(v), nil
	}
}

func parseDoubleQuoted(s string) (string, error) {
	var b strings.Builder
	for i := 0; i < len(s); i++ {
		ch := s[i]
		if ch == '\\' {
			if i+1 >= len(s) {
				return "", errors.New("unclosed double quote")
			}
			i++
			switch s[i] {
			case 'n':
				b.WriteByte('\n')
			case 'r':
				b.WriteByte('\r')
			case 't':
				b.WriteByte('\t')
			case '"':
				b.WriteByte('"')
			case '\\':
				b.WriteByte('\\')
			default:
				b.WriteByte('\\')
				b.WriteByte(s[i])
			}
			continue
		}
		if ch == '"' {
			rest := strings.TrimSpace(s[i+1:])
			if rest != "" && !strings.HasPrefix(rest, "#") {
				return "", errors.New("unexpected trailing characters after closing quote")
			}
			return b.String(), nil
		}
		b.WriteByte(ch)
	}
	return "", errors.New("unclosed double quote")
}

func parseSingleQuoted(s string) (string, error) {
	idx := strings.IndexByte(s, '\'')
	if idx < 0 {
		return "", errors.New("unclosed single quote")
	}
	rest := strings.TrimSpace(s[idx+1:])
	if rest != "" && !strings.HasPrefix(rest, "#") {
		return "", errors.New("unexpected trailing characters after closing quote")
	}
	return s[:idx], nil
}

func stripInlineComment(s string) string {
	for i := 1; i < len(s); i++ {
		if s[i] == '#' && (s[i-1] == ' ' || s[i-1] == '\t') {
			return strings.TrimSpace(s[:i])
		}
	}
	return s
}
