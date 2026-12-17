# 设备信息

选择 `dwyeapi[device]`，从 `dwyeapi.device` 导入 collect_device。此模块只依赖标准库。显式调用才采集，由宿主决定用途、授权、保存和上传范围。

核对 DeviceInfo、DeviceStatus、DeviceSource 和 DeviceErrorCode。按平台验证正常、拒绝、受限和字段缺失。不能将缺失值伪装成稳定设备身份，禁止在日志中输出原始设备标识。
