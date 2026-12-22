//go:build darwin

package device

import (
	"context"
	"errors"
	"io"
	"os"
	"os/exec"
	"time"
)

const (
	darwinIORegPath      = "/usr/sbin/ioreg"
	darwinMaxOutputBytes = 65536
)

var darwinIORegArgs = []string{"-a", "-r", "-d", "1", "-c", "IOPlatformExpertDevice"}

func readPlatformMachineID(timeout time.Duration) (string, EDeviceSource, error) {
	output, err := queryIOReg(darwinIORegPath, darwinIORegArgs, timeout)
	if err != nil {
		return "", "", err
	}
	uuidVal, err := parsePlatformUUIDFromPlist(output)
	if err != nil {
		return "", "", err
	}
	return uuidVal, SourceMacOSPlatformUUID, nil
}

func queryIOReg(bin string, args []string, timeout time.Duration) ([]byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()

	cmd := exec.CommandContext(ctx, bin, args...)
	cmd.Stdin = nil
	cmd.Stderr = io.Discard

	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return nil, &collectionError{code: ErrorCommandFailed}
	}

	if err := cmd.Start(); err != nil {
		return nil, classifyStartError(err)
	}

	// 读取上限在流式读取期间强制执行，避免异常输出耗尽内存。
	buf, readErr := io.ReadAll(io.LimitReader(stdout, darwinMaxOutputBytes+1))
	exceeded := len(buf) > darwinMaxOutputBytes
	if exceeded && cmd.Process != nil {
		_ = cmd.Process.Kill()
	}
	_ = stdout.Close()

	waitErr := cmd.Wait()
	if errors.Is(ctx.Err(), context.DeadlineExceeded) {
		return nil, &collectionError{code: ErrorTimeout}
	}
	if exceeded {
		return nil, &collectionError{code: ErrorInvalidValue}
	}
	if readErr != nil || waitErr != nil {
		return nil, &collectionError{code: ErrorCommandFailed}
	}
	return buf, nil
}

func classifyStartError(err error) error {
	switch {
	case errors.Is(err, os.ErrNotExist), errors.Is(err, exec.ErrNotFound):
		return &collectionError{code: ErrorNotFound}
	case errors.Is(err, os.ErrPermission):
		return &collectionError{code: ErrorPermissionDenied}
	default:
		return &collectionError{code: ErrorCommandFailed}
	}
}
