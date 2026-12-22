//go:build !darwin && !linux && !windows

package device

import "time"

func readPlatformMachineID(_ time.Duration) (string, EDeviceSource, error) {
	return "", "", &collectionError{code: ErrorUnsupportedPlatform}
}
