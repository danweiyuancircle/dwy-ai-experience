//go:build linux

package device

import "time"

const (
	linuxPrimaryMachineIDPath = "/etc/machine-id"
	linuxDBusMachineIDPath    = "/var/lib/dbus/machine-id"
)

func readPlatformMachineID(_ time.Duration) (string, EDeviceSource, error) {
	return readLinuxMachineIDFromPaths(linuxPrimaryMachineIDPath, linuxDBusMachineIDPath)
}
