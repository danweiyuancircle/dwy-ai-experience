//go:build windows

package device

import (
	"errors"
	"os"
	"time"

	"golang.org/x/sys/windows/registry"
)

const (
	windowsCryptoKeyPath    = `SOFTWARE\Microsoft\Cryptography`
	windowsMachineGUIDName  = "MachineGuid"
	windowsMaxMachineGUID   = 128
)

func readPlatformMachineID(_ time.Duration) (string, EDeviceSource, error) {
	key, err := registry.OpenKey(registry.LOCAL_MACHINE, windowsCryptoKeyPath, registry.QUERY_VALUE|registry.WOW64_64KEY)
	if err != nil {
		return "", "", classifyWindowsRegistryError(err)
	}
	defer func() { _ = key.Close() }()

	value, valType, err := key.GetStringValue(windowsMachineGUIDName)
	if err != nil {
		return "", "", classifyWindowsRegistryError(err)
	}
	if valType != registry.SZ || len(value) < 1 || len(value) > windowsMaxMachineGUID {
		return "", "", &collectionError{code: ErrorInvalidValue}
	}
	return value, SourceWindowsMachineGUID, nil
}

func classifyWindowsRegistryError(err error) error {
	switch {
	case errors.Is(err, registry.ErrNotExist), errors.Is(err, os.ErrNotExist):
		return &collectionError{code: ErrorNotFound}
	case errors.Is(err, os.ErrPermission):
		return &collectionError{code: ErrorPermissionDenied}
	case errors.Is(err, registry.ErrUnexpectedType):
		return &collectionError{code: ErrorInvalidValue}
	default:
		return &collectionError{code: ErrorCommandFailed}
	}
}
