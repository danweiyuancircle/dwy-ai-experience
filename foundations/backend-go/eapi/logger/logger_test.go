package logger_test

import (
	"bytes"
	"encoding/json"
	"log/slog"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/logger"
)

func TestParseLevel(t *testing.T) {
	cases := []struct {
		input string
		want  slog.Level
		err   bool
	}{
		{"", slog.LevelInfo, false},
		{"   ", slog.LevelInfo, false},
		{"debug", slog.LevelDebug, false},
		{"DEBUG", slog.LevelDebug, false},
		{"info", slog.LevelInfo, false},
		{"Info", slog.LevelInfo, false},
		{"warn", slog.LevelWarn, false},
		{"WARN", slog.LevelWarn, false},
		{"error", slog.LevelError, false},
		{"Error", slog.LevelError, false},
		{"trace", slog.LevelInfo, true},
		{"fatal", slog.LevelInfo, true},
	}

	for _, tc := range cases {
		got, err := logger.ParseLevel(tc.input)
		if tc.err {
			if err == nil {
				t.Errorf("ParseLevel(%q): expected error, got nil", tc.input)
			}
			continue
		}
		if err != nil {
			t.Errorf("ParseLevel(%q): unexpected error: %v", tc.input, err)
		}
		if got != tc.want {
			t.Errorf("ParseLevel(%q): got %v, want %v", tc.input, got, tc.want)
		}
	}
}

func TestDevUsesTextHandlerAndRespectsLevel(t *testing.T) {
	var buf bytes.Buffer
	l, err := logger.New(logger.ELogOptions{
		Environment: config.EnvDev,
		Level:       "warn",
		Output:      &buf,
	})
	if err != nil {
		t.Fatalf("New failed: %v", err)
	}
	defer func() {
		if closeErr := l.Close(); closeErr != nil {
			t.Fatalf("Close without file failed: %v", closeErr)
		}
	}()

	l.Slog().Info("should be filtered")
	l.Slog().Warn("visible warning", "module", "auth")

	out := buf.String()
	if strings.Contains(out, "should be filtered") {
		t.Fatalf("info log should be filtered at warn level: %s", out)
	}
	if !strings.Contains(out, "visible warning") || !strings.Contains(out, "module=auth") {
		t.Fatalf("expected text handler output with key=value, got: %s", out)
	}
	if strings.HasPrefix(strings.TrimSpace(out), "{") {
		t.Fatalf("expected text output in dev mode, got JSON: %s", out)
	}
}

func TestProdAndNonDevUseJSONHandler(t *testing.T) {
	for _, env := range []string{config.EnvProd, config.EnvTest, ""} {
		t.Run("env_"+env, func(t *testing.T) {
			var buf bytes.Buffer
			l, err := logger.New(logger.ELogOptions{
				Environment: env,
				Level:       "debug",
				Output:      &buf,
			})
			if err != nil {
				t.Fatalf("New failed: %v", err)
			}
			defer func() { _ = l.Close() }()

			l.Slog().Debug("hello json", "request_id", "req-1")

			var payload map[string]any
			if err := json.Unmarshal(buf.Bytes(), &payload); err != nil {
				t.Fatalf("expected valid JSON log for env=%q, got %q: %v", env, buf.String(), err)
			}
			if payload["msg"] != "hello json" {
				t.Errorf("expected msg 'hello json', got %v", payload["msg"])
			}
			if payload["request_id"] != "req-1" {
				t.Errorf("expected request_id 'req-1', got %v", payload["request_id"])
			}
			if payload["level"] != "DEBUG" {
				t.Errorf("expected level DEBUG, got %v", payload["level"])
			}
		})
	}
}

func TestNewInvalidLevelReturnsError(t *testing.T) {
	_, err := logger.New(logger.ELogOptions{
		Environment: config.EnvProd,
		Level:       "verbose",
	})
	if err == nil {
		t.Fatal("expected error for unknown log level")
	}
}

func TestFileOutputWritesBothOutputAndFile(t *testing.T) {
	dir := t.TempDir()
	logPath := filepath.Join(dir, "nested", "app.log")
	compress := false

	var buf bytes.Buffer
	l, err := logger.New(logger.ELogOptions{
		Environment: config.EnvProd,
		Level:       "info",
		FilePath:    logPath,
		MaxSizeMB:   10,
		MaxBackups:  3,
		MaxAgeDays:  7,
		Compress:    &compress,
		Output:      &buf,
	})
	if err != nil {
		t.Fatalf("New with file failed: %v", err)
	}

	l.Slog().Info("dual sink message", "user_id", 42)

	if err := l.Close(); err != nil {
		t.Fatalf("Close failed: %v", err)
	}

	if !strings.Contains(buf.String(), "dual sink message") {
		t.Fatalf("expected message in Output buffer, got: %s", buf.String())
	}

	fileBytes, err := os.ReadFile(logPath)
	if err != nil {
		t.Fatalf("read log file failed: %v", err)
	}
	if !strings.Contains(string(fileBytes), "dual sink message") {
		t.Fatalf("expected message in log file, got: %s", string(fileBytes))
	}
}

func TestFileOutputDefaultsAndInvalidParentDir(t *testing.T) {
	dir := t.TempDir()
	logPath := filepath.Join(dir, "default.log")
	var buf bytes.Buffer

	// MaxSizeMB/MaxBackups/MaxAgeDays<=0 且 Compress==nil 走默认值。
	l, err := logger.New(logger.ELogOptions{
		Environment: config.EnvDev,
		FilePath:    logPath,
		Output:      &buf,
	})
	if err != nil {
		t.Fatalf("New with defaults failed: %v", err)
	}
	l.Slog().Info("default rotation")
	if err := l.Close(); err != nil {
		t.Fatalf("Close failed: %v", err)
	}

	// 父路径为普通文件时，创建日志目录应报错。
	blockingFile := filepath.Join(dir, "not-a-dir")
	if err := os.WriteFile(blockingFile, []byte("x"), 0o600); err != nil {
		t.Fatalf("write blocking file failed: %v", err)
	}
	_, err = logger.New(logger.ELogOptions{
		Environment: config.EnvProd,
		FilePath:    filepath.Join(blockingFile, "app.log"),
		Output:      &buf,
	})
	if err == nil {
		t.Fatal("expected error when log parent path is a file")
	}
}
