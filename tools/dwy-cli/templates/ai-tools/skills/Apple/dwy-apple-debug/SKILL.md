---
name: dwy-apple-debug
description: 用户要求在本机打包、更新、安装或启动 macOS Debug 应用，或在 iOS 模拟器上安装、更新或启动 Debug 应用时使用。普通编译、自动化测试、真机调试和商店归档沿用项目对应入口。
---

# Apple 本地调试

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。按 `dwy-apple-appkit` 的商品与权益指南验收。启动后核对 StoreKit 实际环境和商品。发现 `XcodeTest` 或 `Octane` 时停止购买验收，排查残留配置，重新启动并复核。

调试 AppleAppKit 组件时，先核对源码版本，按 `dwy-apple-appkit` 的 Playground 指南定位示例。macOS 在基础库根运行 `swift run MacControlsGallery --page toast`，可将页面名改为 `loading`。iOS 按 `foundations/apple/Examples/IOSControls/project.yml` 生成工程，选 `IOSPlayground` scheme 和目标模拟器，启动后按组件名搜索。区分组件预览与业务应用，不覆盖业务安装；单独报告构建、启动和实际交互结果。

- **iOS 模拟器**：按 [iOS QA 调试流程](references/ios-simulator.md) 选择系统，用 [QA 设备脚本](scripts/ios_qa_device.py) 查找或创建设备，然后构建、安装和启动。
- **macOS 应用**：按下方流程构建、安装和启动本机 Debug 应用。

## macOS 本地 Debug 打包

每次从当前工作区执行 Debug 构建，将最新结果原位安装并启动。本机只保留一个可搜索、可启动的同 Bundle ID 应用。直接调用随 Skill 分发的 [构建安装脚本](scripts/build_debug.py)，本轮参数从当前仓库和本机安装发现。

### 读取本轮参数

1. **工程与产物。** 先读项目约定、工程生成配置、已有构建脚本和 Xcode scheme。需要消除歧义时，用 `xcodebuild -list` 或限定工程、scheme、Debug 和 macOS 目标的 `-showBuildSettings`，只提取应用 target 的 `PRODUCT_BUNDLE_IDENTIFIER`、`FULL_PRODUCT_NAME`、`TARGET_BUILD_DIR`、`DEVELOPMENT_TEAM` 和签名权限路径。沿用项目的架构、工具链、依赖锁定参数和独立的固定 Debug 构建目录。将本次构建生成的临时包传给 `--product`，脚本会在安装启动成功后清理它。把工程生成等前置步骤放在共享脚本锁内的构建命令里。构建号写进包元数据。
2. **安装与签名。** 核对当前进程、已安装包的 Bundle ID、团队和签名权限。沿用 `/Applications` 或 `~/Applications` 中唯一现有的 Debug 安装，文件名传给 `--app`。首次安装使用实际产物名称，默认落到 `~/Applications`。脚本要求 Apple Development 签名与 Debug 的 `com.apple.security.get-task-allow` 权利。正式安装冲突时停止覆盖。

### 执行

```bash
/usr/bin/python3 "$SKILL_DIR/scripts/build_debug.py" \
  --app 'Example.app' --bundle-id com.example.app --team-id YOURTEAMID \
  --product "$PWD/build/Debug.noindex/Build/Products/Debug/Example.app" -- \
  xcodebuild -project Example.xcodeproj -scheme Example -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/build/Debug.noindex" build
```

`SKILL_DIR` 是当前已同步的 Skill 根目录。在项目规定的目录执行。

### 搜索出现多个应用时

- 按脚本列出的每个路径核对平台、构建配置和归属。同一 Bundle ID 可能同时对应 macOS Release、iOS 真机或模拟器产物及归档，这些都计入搜索结果。不能通过包装脚本、白名单或按平台过滤结果让验收通过。
- 对已确认可丢弃的旧 macOS Debug 包，从工程根运行，在命令的 `--` 之前为每个包传入 `--stale-debug '精确路径'`。脚本只接受当前工程内同名的 `Build/Products/Debug` 产物，复核团队、签名和调试权限，在新包验签和旧实例退出后注销并清理。其他布局先核实来源，不能靠文件名批量删除。
- 需保留的产物从构建入口使用固定的 `.noindex` 输出目录。已有 Release、归档和其他平台产物须保留；迁移前核对引用方及移动权限，迁移后注销旧注册并重新查询。仅改变后续输出路径不能消除已存在的结果。无法安全处理的路径列为阻塞项。
- 完成标准是固定安装路径为 Spotlight 与 LaunchServices 合并后的唯一结果。重新运行未加排除的原始查询，区分实际删除、保留及仍可发现的路径；运行实例数仅用于启动验证。

### 安装验证

脚本构建并验签新包后退出旧实例，在固定路径原子替换应用包。安装只处理应用包，继续使用原有沙盒、App Group 和用户配置。构建或验签失败时沿用原安装。启动失败时用暂存的旧包恢复，启动成功立即清理暂存。

安装前后按 Bundle ID 核对 Spotlight 和 LaunchServices。构建产物在成功启动后注销并清理。发现历史副本时核对其来源，清理已确认可丢弃的 Debug 产物。保留正式归档和仍需要的回滚包时，将包放在 `.noindex` 目录并注销旧路径及残留注册，仅改扩展名仍可能被 Spotlight 搜到。完成后复查两处查询，唯一可发现的应用应为固定安装路径。项目带扩展时，同时核对扩展只注册在该安装包内。

交付时报告实际安装路径、构建与启动结果。需要验收设备档案、登录或 GUI 时，从实际运行的应用验证。
