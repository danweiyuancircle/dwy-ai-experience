package device

import (
	"bytes"
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"time"
)

func TestCollect_ParameterValidation(t *testing.T) {
	badNamespaces := []string{
		"",
		"Uppercase",
		"has space",
		"has/slash",
		strings.Repeat("a", 129),
	}
	for _, ns := range badNamespaces {
		if _, err := Collect(ns); err == nil {
			t.Fatalf("expected error for invalid namespace %q", ns)
		}
	}

	badTimeouts := []time.Duration{
		0,
		-time.Second,
		30*time.Second + time.Millisecond,
	}
	for _, to := range badTimeouts {
		if _, err := Collect("dwy.app", to); err == nil {
			t.Fatalf("expected error for invalid timeout %v", to)
		}
	}
}

func TestNormalizeMachineID(t *testing.T) {
	cases := []struct {
		name    string
		raw     string
		source  EDeviceSource
		want    string
		wantErr EDeviceErrorCode
	}{
		{
			name:   "macos standard uuid with whitespace",
			raw:    "  63CAD98B-56E5-57D4-AF2F-8E8E9BA91454\n",
			source: SourceMacOSPlatformUUID,
			want:   "63cad98b56e557d4af2f8e8e9ba91454",
		},
		{
			name:   "windows 32 hex",
			raw:    "0123456789ABCDEF0123456789abcdef",
			source: SourceWindowsMachineGUID,
			want:   "0123456789abcdef0123456789abcdef",
		},
		{
			name:   "linux 32 hex",
			raw:    "0123456789abcdef0123456789abcdef\n",
			source: SourceLinuxMachineID,
			want:   "0123456789abcdef0123456789abcdef",
		},
		{
			name:    "linux rejects dashed uuid",
			raw:     "63cad98b-56e5-57d4-af2f-8e8e9ba91454",
			source:  SourceLinuxMachineID,
			wantErr: ErrorInvalidValue,
		},
		{
			name:    "all zero rejected",
			raw:     "00000000-0000-0000-0000-000000000000",
			source:  SourceMacOSPlatformUUID,
			wantErr: ErrorInvalidValue,
		},
		{
			name:    "all zero linux rejected",
			raw:     "00000000000000000000000000000000",
			source:  SourceLinuxMachineID,
			wantErr: ErrorInvalidValue,
		},
		{
			name:    "non hex rejected",
			raw:     "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz",
			source:  SourceLinuxDBusMachineID,
			wantErr: ErrorInvalidValue,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got, err := normalizeMachineID(tc.raw, tc.source)
			if tc.wantErr != "" {
				var ce *collectionError
				if !errors.As(err, &ce) || ce.code != tc.wantErr {
					t.Fatalf("expected error %q, got %v", tc.wantErr, err)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got != tc.want {
				t.Fatalf("got %q, want %q", got, tc.want)
			}
		})
	}
}

func TestDeriveFingerprint_MatchesPythonContract(t *testing.T) {
	// 与 foundations/backend-py/src/dwyeapi/device/collector.py HMAC-SHA256 逐字节对齐。
	vectors := []struct {
		normalized string
		namespace  string
		want       string
	}{
		{
			normalized: "63cad98b56e557d4af2f8e8e9ba91454",
			namespace:  "dwy.app.demo",
			want:       "a05327f87d9b5e4e71ee049c059e6917e4f8e287e4cdbe520574743291661eff",
		},
		{
			normalized: "0123456789abcdef0123456789abcdef",
			namespace:  "adbox",
			want:       "97a83949c444cf1e1b91e289faa60d2748d4baeb30fe093cd25a13c6f4bf8afd",
		},
	}

	for _, vec := range vectors {
		got := deriveFingerprint(vec.normalized, vec.namespace)
		if got != vec.want {
			t.Fatalf("deriveFingerprint(%q, %q) = %q, want %q", vec.normalized, vec.namespace, got, vec.want)
		}
		if len(got) != 64 {
			t.Fatalf("expected 64-char hex, got %d", len(got))
		}
	}
}

func TestParsePlatformUUIDFromPlist(t *testing.T) {
	validPlist := []byte(`<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><array><dict>
<key>Nested</key><dict><key>IOPlatformUUID</key><string>IGNORED</string></dict>
<key>IOPlatformUUID</key><string>63CAD98B-56E5-57D4-AF2F-8E8E9BA91454</string>
</dict></array></plist>`)
	gotUUID, err := parsePlatformUUIDFromPlist(validPlist)
	if err != nil || gotUUID != "63CAD98B-56E5-57D4-AF2F-8E8E9BA91454" {
		t.Fatalf("parsePlatformUUIDFromPlist failed: got=%q err=%v", gotUUID, err)
	}

	badPlists := [][]byte{
		[]byte("not xml"),
		[]byte(`<plist version="1.0"><array></array></plist>`),
		[]byte(`<plist version="1.0"><array><dict><key>IOPlatformUUID</key><integer>1</integer></dict></array></plist>`),
		[]byte(`<plist version="1.0"><array><dict><key>IOPlatformUUID</key><string>A</string></dict><dict></dict></array></plist>`),
		bytes.Join([][]byte{[]byte(`<plist version="1.0"><array><dict><key>IOPlatformUUID</key><string>`), bytes.Repeat([]byte("a"), 129), []byte(`</string></dict></array></plist>`)}, nil),
	}
	for i, bp := range badPlists {
		if _, err := parsePlatformUUIDFromPlist(bp); err == nil {
			t.Fatalf("expected invalid plist error for case %d", i)
		}
	}
}

func TestReadLinuxMachineIDFromPaths(t *testing.T) {
	dir := t.TempDir()
	primary := filepath.Join(dir, "machine-id")
	dbus := filepath.Join(dir, "dbus-machine-id")

	// 两者皆不存在 -> not_found
	if _, _, err := readLinuxMachineIDFromPaths(primary, dbus); err == nil {
		t.Fatal("expected not_found error")
	} else {
		var ce *collectionError
		if !errors.As(err, &ce) || ce.code != ErrorNotFound {
			t.Fatalf("expected ErrorNotFound, got %v", err)
		}
	}

	// 仅 dbus 存在 -> 回退到 dbus
	if err := os.WriteFile(dbus, []byte("0123456789abcdef0123456789abcdef\n"), 0o600); err != nil {
		t.Fatalf("write dbus failed: %v", err)
	}
	raw, src, err := readLinuxMachineIDFromPaths(primary, dbus)
	if err != nil || src != SourceLinuxDBusMachineID || strings.TrimSpace(raw) != "0123456789abcdef0123456789abcdef" {
		t.Fatalf("expected dbus fallback, got raw=%q src=%q err=%v", raw, src, err)
	}

	// 主文件超长 (>128B) -> 不回退 dbus，直接 invalid_value
	if err := os.WriteFile(primary, bytes.Repeat([]byte("a"), 129), 0o600); err != nil {
		t.Fatalf("write oversize primary failed: %v", err)
	}
	if _, _, err := readLinuxMachineIDFromPaths(primary, dbus); err == nil {
		t.Fatal("expected invalid_value for oversize primary")
	} else {
		var ce *collectionError
		if !errors.As(err, &ce) || ce.code != ErrorInvalidValue {
			t.Fatalf("expected ErrorInvalidValue, got %v", err)
		}
	}

	// 主文件含非 ASCII -> invalid_value
	if err := os.WriteFile(primary, []byte{0xff, 0xfe}, 0o600); err != nil {
		t.Fatalf("write non-ascii primary failed: %v", err)
	}
	if _, _, err := readLinuxMachineIDFromPaths(primary, dbus); err == nil {
		t.Fatal("expected invalid_value for non-ascii primary")
	} else {
		var ce *collectionError
		if !errors.As(err, &ce) || ce.code != ErrorInvalidValue {
			t.Fatalf("expected ErrorInvalidValue, got %v", err)
		}
	}

	// 主文件正常 -> 使用主文件
	if err := os.WriteFile(primary, []byte("fedcba9876543210fedcba9876543210\n"), 0o600); err != nil {
		t.Fatalf("write primary failed: %v", err)
	}
	raw, src, err = readLinuxMachineIDFromPaths(primary, dbus)
	if err != nil || src != SourceLinuxMachineID || strings.TrimSpace(raw) != "fedcba9876543210fedcba9876543210" {
		t.Fatalf("expected primary machine-id, got raw=%q src=%q err=%v", raw, src, err)
	}
}

func TestFailedInfo_StatusClassification(t *testing.T) {
	sys := ESystemInfo{SystemName: "Plan9", Architecture: "amd64"}
	unsup := failedInfo("", &collectionError{code: ErrorUnsupportedPlatform}, sys)
	if unsup.Status != StatusUnsupported || unsup.ErrorCode != ErrorUnsupportedPlatform || unsup.SchemeVersion != SchemeVersion {
		t.Fatalf("unexpected unsupported info: %+v", unsup)
	}

	unavail := failedInfo(SourceLinuxMachineID, &collectionError{code: ErrorPermissionDenied}, sys)
	if unavail.Status != StatusUnavailable || unavail.ErrorCode != ErrorPermissionDenied || unavail.Source != SourceLinuxMachineID {
		t.Fatalf("unexpected unavailable info: %+v", unavail)
	}
}

func TestCollect_HostPlatformSmoke(t *testing.T) {
	info1, err := Collect("dwy.test_ns-1")
	if err != nil {
		t.Fatalf("Collect failed: %v", err)
	}
	if info1.SchemeVersion != SchemeVersion {
		t.Fatalf("expected scheme_version %d, got %d", SchemeVersion, info1.SchemeVersion)
	}
	if runtime.GOOS == "darwin" {
		if info1.Status != StatusAvailable || info1.Source != SourceMacOSPlatformUUID {
			t.Fatalf("expected available darwin device info, got %+v", info1)
		}
		if len(info1.Fingerprint) != 64 {
			t.Fatalf("expected 64-char fingerprint, got %q", info1.Fingerprint)
		}

		info2, err := Collect("dwy.test_ns-1")
		if err != nil {
			t.Fatalf("second Collect failed: %v", err)
		}
		if info1.Fingerprint != info2.Fingerprint {
			t.Fatalf("fingerprint not deterministic: %q vs %q", info1.Fingerprint, info2.Fingerprint)
		}

		otherNS, err := Collect("dwy.other_ns")
		if err != nil {
			t.Fatalf("other namespace Collect failed: %v", err)
		}
		if info1.Fingerprint == otherNS.Fingerprint {
			t.Fatal("different namespaces must produce different fingerprints")
		}
	}
}
