package device

import (
	"bytes"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/xml"
	"errors"
	"io"
	"os"
	"regexp"
	"runtime"
	"strings"
	"time"
)

// EDeviceSource 表示实际读取的系统原生设备标识来源；标签本身不参与指纹派生。
type EDeviceSource string

const (
	SourceWindowsMachineGUID EDeviceSource = "windows_machine_guid"
	SourceMacOSPlatformUUID  EDeviceSource = "macos_platform_uuid"
	SourceLinuxMachineID     EDeviceSource = "linux_machine_id"
	SourceLinuxDBusMachineID EDeviceSource = "linux_dbus_machine_id"
)

// EDeviceStatus 区分采集成功、系统身份不可读与平台不支持三种状态。
type EDeviceStatus string

const (
	StatusAvailable   EDeviceStatus = "available"
	StatusUnavailable EDeviceStatus = "unavailable"
	StatusUnsupported EDeviceStatus = "unsupported"
)

// EDeviceErrorCode 表示可安全记录日志的失败分类，不携带命令输出或原始系统值。
type EDeviceErrorCode string

const (
	ErrorUnsupportedPlatform EDeviceErrorCode = "unsupported_platform"
	ErrorNotFound            EDeviceErrorCode = "not_found"
	ErrorPermissionDenied    EDeviceErrorCode = "permission_denied"
	ErrorTimeout             EDeviceErrorCode = "timeout"
	ErrorInvalidValue        EDeviceErrorCode = "invalid_value"
	ErrorCommandFailed       EDeviceErrorCode = "command_failed"
)

const (
	// SchemeVersion 标识当前 HMAC-SHA256 指纹派生协议版本。
	SchemeVersion = 1

	defaultCommandTimeout = 2 * time.Second
	maxCommandTimeout     = 30 * time.Second
	zeroNormalizedID      = "00000000000000000000000000000000"
)

var (
	namespaceRe = regexp.MustCompile(`^[a-z0-9._-]{1,128}$`)
	hex32Re     = regexp.MustCompile(`^[0-9a-fA-F]{32}$`)
	uuidOrHexRe = regexp.MustCompile(`^(?:[0-9a-fA-F]{32}|[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})$`)
)

// ESystemInfo 提供辅助性的操作系统与架构信息，不参与指纹派生。
type ESystemInfo struct {
	SystemName    string `json:"system_name"`
	SystemRelease string `json:"system_release"`
	SystemVersion string `json:"system_version"`
	Architecture  string `json:"architecture"`
}

// EDeviceInfo 表示产品域内的设备指纹采集结果，公开字段不包含原始系统身份。
type EDeviceInfo struct {
	Fingerprint   string           `json:"fingerprint,omitempty"`
	SchemeVersion int              `json:"scheme_version"`
	Source        EDeviceSource    `json:"source,omitempty"`
	Status        EDeviceStatus    `json:"status"`
	ErrorCode     EDeviceErrorCode `json:"error_code,omitempty"`
	System        ESystemInfo      `json:"system"`
}

type collectionError struct {
	code EDeviceErrorCode
}

func (e *collectionError) Error() string {
	return string(e.code)
}

// Collect 采集当前主机在指定产品域 namespace 下的稳定设备指纹。
// namespace 必须匹配 ^[a-z0-9._-]{1,128}$，timeout 默认 2s 且须在 (0, 30s] 内；
// 参数非法时返回 error（不回显输入值）；系统采集失败时不返回 error，而是通过 Status/ErrorCode 表达。
func Collect(namespace string, timeout ...time.Duration) (EDeviceInfo, error) {
	if !namespaceRe.MatchString(namespace) {
		return EDeviceInfo{}, errors.New("namespace must contain 1..128 lowercase ASCII product-domain characters")
	}

	cmdTimeout := defaultCommandTimeout
	if len(timeout) > 0 {
		cmdTimeout = timeout[0]
	}
	if cmdTimeout <= 0 || cmdTimeout > maxCommandTimeout {
		return EDeviceInfo{}, errors.New("timeout must be in (0, 30s]")
	}

	sysInfo := collectSystemInfo()
	raw, source, err := readPlatformMachineID(cmdTimeout)
	if err != nil {
		return failedInfo(source, err, sysInfo), nil
	}

	normalized, err := normalizeMachineID(raw, source)
	if err != nil {
		return failedInfo(source, err, sysInfo), nil
	}

	return EDeviceInfo{
		Fingerprint:   deriveFingerprint(normalized, namespace),
		SchemeVersion: SchemeVersion,
		Source:        source,
		Status:        StatusAvailable,
		System:        sysInfo,
	}, nil
}

func failedInfo(source EDeviceSource, err error, sysInfo ESystemInfo) EDeviceInfo {
	code := ErrorCommandFailed
	var ce *collectionError
	if errors.As(err, &ce) {
		code = ce.code
	}
	status := StatusUnavailable
	if code == ErrorUnsupportedPlatform {
		status = StatusUnsupported
	}
	return EDeviceInfo{
		SchemeVersion: SchemeVersion,
		Source:        source,
		Status:        status,
		ErrorCode:     code,
		System:        sysInfo,
	}
}

func normalizeMachineID(raw string, source EDeviceSource) (string, error) {
	value := strings.TrimSpace(raw)
	pattern := hex32Re
	if source == SourceWindowsMachineGUID || source == SourceMacOSPlatformUUID {
		pattern = uuidOrHexRe
	}
	if !pattern.MatchString(value) {
		return "", &collectionError{code: ErrorInvalidValue}
	}
	normalized := strings.ToLower(strings.ReplaceAll(value, "-", ""))
	if normalized == zeroNormalizedID {
		return "", &collectionError{code: ErrorInvalidValue}
	}
	return normalized, nil
}

func deriveFingerprint(normalizedHexASCII, namespace string) string {
	mac := hmac.New(sha256.New, []byte(normalizedHexASCII))
	mac.Write([]byte("dwy.device.v1:" + namespace))
	return hex.EncodeToString(mac.Sum(nil))
}

func collectSystemInfo() ESystemInfo {
	name := runtime.GOOS
	switch runtime.GOOS {
	case "darwin":
		name = "Darwin"
	case "linux":
		name = "Linux"
	case "windows":
		name = "Windows"
	}
	return ESystemInfo{
		SystemName:   truncateString(name, 32),
		Architecture: truncateString(runtime.GOARCH, 32),
	}
}

func truncateString(s string, maxLen int) string {
	if len(s) <= maxLen {
		return s
	}
	return s[:maxLen]
}

const (
	maxPlatformUUIDLen  = 128
	linuxMaxIDFileBytes = 128
)

// parsePlatformUUIDFromPlist 解析 ioreg -a 输出的 XML plist，严格限定顶层 <array> 仅含单个 <dict> 且存在字符串型 IOPlatformUUID。
func parsePlatformUUIDFromPlist(data []byte) (string, error) {
	dec := xml.NewDecoder(bytes.NewReader(data))
	dec.Strict = true

	var (
		inPlist        bool
		inTopArray     bool
		topDictCount   int
		dictDepth      int
		pendingUUIDKey bool
		foundUUID      string
		hasUUID        bool
	)

	for {
		tok, err := dec.Token()
		if errors.Is(err, io.EOF) {
			break
		}
		if err != nil {
			return "", &collectionError{code: ErrorInvalidValue}
		}

		switch t := tok.(type) {
		case xml.StartElement:
			switch t.Name.Local {
			case "plist":
				inPlist = true
			case "array":
				if inPlist && !inTopArray && dictDepth == 0 {
					inTopArray = true
				} else if inTopArray && dictDepth == 1 {
					pendingUUIDKey = false
					if err := dec.Skip(); err != nil {
						return "", &collectionError{code: ErrorInvalidValue}
					}
				}
			case "dict":
				if inTopArray && dictDepth == 0 {
					topDictCount++
					if topDictCount > 1 {
						return "", &collectionError{code: ErrorInvalidValue}
					}
					dictDepth = 1
				} else if dictDepth == 1 {
					pendingUUIDKey = false
					if err := dec.Skip(); err != nil {
						return "", &collectionError{code: ErrorInvalidValue}
					}
				}
			case "key":
				if dictDepth == 1 {
					var keyName string
					if err := dec.DecodeElement(&keyName, &t); err != nil {
						return "", &collectionError{code: ErrorInvalidValue}
					}
					pendingUUIDKey = keyName == "IOPlatformUUID"
				}
			case "string":
				if dictDepth == 1 && pendingUUIDKey {
					var val string
					if err := dec.DecodeElement(&val, &t); err != nil {
						return "", &collectionError{code: ErrorInvalidValue}
					}
					foundUUID = val
					hasUUID = true
					pendingUUIDKey = false
				}
			default:
				if dictDepth == 1 && pendingUUIDKey {
					return "", &collectionError{code: ErrorInvalidValue}
				}
			}
		case xml.EndElement:
			switch t.Name.Local {
			case "dict":
				if dictDepth > 0 {
					dictDepth--
				}
			case "array":
				if dictDepth == 0 && inTopArray {
					inTopArray = false
				}
			case "plist":
				inPlist = false
			}
		}
	}

	if topDictCount != 1 || !hasUUID {
		return "", &collectionError{code: ErrorInvalidValue}
	}
	trimmed := strings.TrimSpace(foundUUID)
	if len(trimmed) < 1 || len(trimmed) > maxPlatformUUIDLen {
		return "", &collectionError{code: ErrorInvalidValue}
	}
	return foundUUID, nil
}

func readLinuxMachineIDFromPaths(primaryPath, dbusPath string) (string, EDeviceSource, error) {
	raw, err := readBoundedASCIIFile(primaryPath, linuxMaxIDFileBytes)
	if err == nil {
		return raw, SourceLinuxMachineID, nil
	}
	if !errors.Is(err, os.ErrNotExist) {
		return "", "", classifyLinuxReadError(err)
	}

	raw, err = readBoundedASCIIFile(dbusPath, linuxMaxIDFileBytes)
	if err == nil {
		return raw, SourceLinuxDBusMachineID, nil
	}
	if errors.Is(err, os.ErrNotExist) {
		return "", "", &collectionError{code: ErrorNotFound}
	}
	return "", "", classifyLinuxReadError(err)
}

func readBoundedASCIIFile(path string, maxBytes int64) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer func() { _ = f.Close() }()

	buf, err := io.ReadAll(io.LimitReader(f, maxBytes+1))
	if err != nil {
		return "", err
	}
	if int64(len(buf)) > maxBytes {
		return "", &collectionError{code: ErrorInvalidValue}
	}
	for _, b := range buf {
		if b > 0x7f {
			return "", &collectionError{code: ErrorInvalidValue}
		}
	}
	return string(buf), nil
}

func classifyLinuxReadError(err error) error {
	var ce *collectionError
	if errors.As(err, &ce) {
		return ce
	}
	if errors.Is(err, os.ErrPermission) {
		return &collectionError{code: ErrorPermissionDenied}
	}
	return &collectionError{code: ErrorCommandFailed}
}
