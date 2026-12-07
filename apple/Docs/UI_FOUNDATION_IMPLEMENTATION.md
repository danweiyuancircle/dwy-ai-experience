# Apple UI 首批组件实现与验证

日期：2026-11-12。0.8.0-beta.1 已发布，Apple CI 的 macOS 26 arm64 测试与 iOS 18 平台构建通过；本地 macOS 26 真实交互验收仍未完成。本文首批验证记录保留当时边界，后续接入以文末增量记录为准。总方案见 `apple/Docs/UI_FOUNDATION_PLAN.md`。

## 产品与实现

| 范围 | iOS 18+ | macOS 26+ Apple Silicon |
|---|---|---|
| 产品 | EIOSUI | EMacUI |
| 源码 | `apple/Sources/iOS/edesign-kit/` | `apple/Sources/macOS/edesign-kit/` |
| 主题 | EControlTheme、EAccentColors | EControlTheme、ESemanticColors、ETypography、ESpacing |
| 操作 | EButton、EIconAction、EMenu、EMenuItem、EActionGroup、EToolbarIconItem | EButton、EIconAction、EMenu、EActionGroup |
| 选择 | EPicker（menu/segmented）、ESwitch | EPicker（menu/segmented）、ESwitch、ECheckbox |
| 输入 | ETextField、ESecureField、ESearchField、EField、EForm | ETextField、ESecureField、ESearchField、EField、EForm、EComboBox |
| 内容 | ECard、ESettingsRow、ELabelValue、EStatusBadge、EStateView | ECard、ESettingsRow、ELabelValue、EStatusBadge、EContentState |
| 反馈 | ENotice、ENoticeCenter、ENoticeHost、EToast、EInlineNotice、EProgressValue、ETaskProgress、EBlockingProgressOverlay | ENotice、EToastMessage、EToast、EProgressFraction、ETaskProgress |
| 独立示例 | `apple/Examples/IOSControls/` | `apple/Examples/MacControls/` |

两端共享 EMacUI / EIOSUI 的组件语义，各自实现。外观偏好由 `EThemeManager` 管理，沿用已有持久化键。控件主题只承载值，业务服务和任务由宿主注入。

### E 前缀命名

当前公开的 `EMacUI`、`EIOSUI` 类型统一使用大写 `E` 前缀，视图修饰器使用小写 `e` 前缀。业务设置、帮助反馈、关于、权限说明、登录页面和外观选择也遵循同一规则。命名调整沿用原组件实现和持久化键。

已有调用方升级到包含本次更名的版本后，把旧组件和配置类型加 `E`，例如 `BusinessStandardSettings` 改为 `EBusinessStandardSettings`，`ThemeManager` 改为 `EThemeManager`。把 `businessSettingsSheet`、`businessPreferences`、`macPaywall` 分别改为 `eBusinessSettingsSheet`、`eBusinessPreferences`、`eMacPaywall`。原 `MacBusinessSheet` 直接使用 `ESheet`。

新工程模板使用 0.22.0 的 API。已有项目增补平台时，生成器保留现有依赖版本，并为 0.22.0 之前的依赖使用旧 UI 名称。

以下记录对应首批控件的历史调整。

首批未发布 API 统一使用 E 前缀，主题修饰器使用 `eControlTheme` / `eControlPlacement`。平台由所导入的模块区分：iOS 导入 EIOSUI，Mac 导入 EMacUI；同名 EButton 仍是两端各自实现，不表示已经共享了控件源码。跨平台应用按平台选择 import，需要同时导入时使用模块限定名，例如 `EMacUI.EButton`。

这次直接替换未发布的旧前缀，不保留旧名称别名。组件源文件、示例、测试及本文档同步采用新名称；产品名、target、平台目录和既有 ThemeManager 不改名。

默认品牌、语义字体与间距来自 `apple/Docs/DESIGN_TOKENS.md`。每个独立 scene/窗口装配本端主题；产品通过品牌配置统一覆盖，资源通过 Text/Label 等原生入口传入。危险角色不随品牌覆盖。

原生按钮负责 pressed/keyboard/disabled；busy 保留名称并阻止重复动作。iOS 浮动操作在 26+ 使用原生玻璃，18 保留标准样式。内容卡片不默认玻璃化。Menu 内继续使用系统 Button/Toggle/Section，不另造菜单模型。

iOS `EMenu` 的自定义 `label` 由所在容器提供外观，可直接放进系统工具栏或使用页面已画好的触发器。内容区需要标准按钮外观时使用标题或图标初始化器。有“按钮保持原位”要求的 Sheet 挂在页面上，工具栏按钮只更新呈现状态。

`EKeyboardButton` 通过 `input:` 接受 UIKit 或第三方输入宿主，通过 `focus:` 接受 SwiftUI 字段的 `FocusState` 绑定。UIKit 宿主也可直接使用 `EKeyboard.request(for:)` 与 `EKeyboard.dismiss(for:)`。获得输入焦点后，软件键盘仍由系统根据当前输入设备决定是否显示。

EComboBox 改用原生 NSComboBox，关闭自动补全，明确激活提交与失焦通知分开；候选去重、过滤和重排保持文本身份。原生弹层替代旧 overlay，完整键盘与 IME 行为仍需目标系统验收，不能沿用旧原型的行为结论。

两端提示均处理消息替换、取消、焦点/交互停留与动态 VoiceOver。非关键成功可计时消失，重要错误持久显示。公告采用宿主 locale 并保留调用方资源 bundle。两端 API 保留各自生命周期模型，不强行合并为共享状态机。

iOS 新代码直接用 `EToast` 显示短暂反馈，由宿主管理展示与消失时机。需要留在页面供用户阅读或处理的信息使用 `EInlineNotice`，动作与关闭同行，辅助字号允许纵向增长。两者共用主题背景、16pt 圆角、物理像素边框和语义图标。`ENotice` 的短暂消息构造器仅供既有调用兼容，新代码禁止通过 `ENotice` 或 `ENoticeCenter` 间接创建 Toast。`ENoticeHost` 的 actions 槽用于持久消息，业务处理完成后关闭或更新提示。

## macOS 状态栏

应用在 `App` 的场景中挂一个 `EStatusMenu`，传入图标或动态标签。菜单内容可用 `EStatusMenuLayout` 组合标题、业务区和底部命令。底部默认包含退出，可以传入设置、退出或其他命令的任意组合。传空数组会同时隐藏命令区和分隔线。共享组件支持配置子菜单的悬停延迟，应用用 `EStatusMenuSubmenus` 管理同层打开状态，用 `eStatusMenuSubmenu` 挂到对应行。

需要显示其他窗口的业务动作通过 `eStatusMenuPresentation.perform` 先收起菜单，再交给应用路由。拿到具体窗口后，可用 `EMainWindow.bringForward` 调前。菜单栏的自动隐藏与窗口的空间切换遵循 macOS 的系统设置。

## 独立接入

iOS 完整入口见 `apple/Examples/IOSControls/IOSControlsApp.swift`；包含本地化资源、标准/品牌主题、原生导航、表单、状态和提示宿主。Mac 完整入口见 `apple/Examples/MacControls/Sources/MacControlsGallery/MacControlsGallery.swift`。

这些示例只依赖对应公开产品。示例的仓内相对路径用于验证当前未发布源码，不是业务工程应提交的依赖方式。

```sh
# 仓库根：Mac 定向与完整回归
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter EMacUITests
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run MacControlsGallery
python3 -m unittest discover -s apple/Tests -p 'test_*.py'

# iOS 展示目录内生成，然后在 Xcode 选择实际目标模拟器运行或测试
cd apple/Examples/IOSControls
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodegen generate
```

导航、确认、sheet、分享/文件选择继续遵守原生实际触发源与窗口所有权规则；本轮没有新增完整呈现框架、页头或检查器 API。设备卡、日志表、付费展示等领域模块仍按总方案准入，未加入基础设计产品。

## 本轮验证

| 检查 | 结果与边界 |
|---|---|
| 根 SwiftPM 完整测试 | 本机 macOS 27.2.1：216 项通过，其中 Mac 组件 14 项；iOS 条件测试在 Mac 不计入覆盖 |
| Mac 组件定向测试 | 14 项通过：默认主题/四种外观对比、长文案/字号、进度边界、原生 Combo 配置与回调/候选/组合文本、提示生命周期与 locale/bundle |
| iOS 独立工程 | Swift 6 包编译和签名测试构建通过，只链接 EIOSUI；未以独立 typecheck 替代工程构建 |
| iOS 18.6 | 12 项单元测试、3 项 XCUITest 通过 |
| iOS 26.5 | 同一组 12+3 项通过 |
| iOS 27.0 | 同一组 12+3 项通过 |
| iOS 实际操作 | 原生键盘输入保留原文并更新绑定；分段双向选择；主按钮左右边缘各触发一次 |
| iOS 单元边界 | 375/393/430 pt 与辅助字号布局、进度拒绝非法数据、主题、提示替换/取消/释放/停留/VoiceOver、资源与公告语言 |
| 视觉核对 | iOS 27 默认中文页面截图核对；Mac 27 窗口默认蓝/危险/忙碌显示和原生 combo 可访问树初步核对，不代表完整矩阵 |
| 模板 | 3 项真实生成测试通过；iOS 18 / Mac 26 arm64，两套依赖图均精确锁定现有已发布版本 |
| Mac 展示产物 | arm64、Mach-O minos 26.0、Info.plist 最低 26.0；ad-hoc 签名验证通过，只保留固定展示 app 路径 |
| CI | Apple runner 改 macos-26，Mac 只构建 arm64、iOS 18 显式构建平台库，避免编译 Mac 示例；未触发远端 Actions |

本轮 Xcode 与 SwiftPM 两套依赖图核对了 pins 的新增、删除和改变，均无版本/revision变化。失效本地 GRDB 镜像仅通过命令级 URL 映射复用已核对标签与提交的缓存；本机路径不写入模板或提交锁文件，验证引起的锁文件 identity 污染已恢复。

本地证据（忽略的构建目录，不作为稳定下载地址）：iOS 工程结果位于 `.build/ios-controls/Logs/Test/`，截图 `.build/ios-controls-evidence27.png`；Mac 展示包 `.build/mac-controls-gallery/MacControlsGallery.app`。

### E 命名调整复验

同日按用户要求，将首批组件及主题的 IOS/Mac 前缀替换为 E，环境及修饰器改为小写 e 前缀；源码文件、测试、示例和规范同步更新。此次为未发布 API 的命名调整，不改变布局、事件、业务或平台基线。工作基于既有未提交实现，HEAD 为 `51a27a0e95a471ab626324ea6a314185f3cea6b9`，未改动已有其他任务内容。

- 根 SwiftPM 全量 216 项通过，包含 Mac 组件 14 项；独立 Mac 展示构建及更新后固定 app 的签名验证通过。
- iOS 独立工程测试构建通过；iOS 18.6、27.0 各 12 项单元测试与 3 项 XCUITest 通过。26.5 的结果属于改名前首批实现，此次纯命名调整未重跑该节点。
- 检查源码与调用处，旧组件前缀及旧修饰器无残留；保留平台 product/target/目录与测试类名。双端同名类型由模块限定，不新增共享控件实现或兼容别名。
- 独立只读命名审查未发现阻断：系统 macOS 条件、既有业务来源引用及 ThemeManager 保持原义，未发现消费文件同时导入两端 UI 模块。
- `git diff --check` 通过；依赖 pins 新增、删除、改变均为空，恢复验证导致的本地镜像 identity 污染。iOS 测试完成后模拟器均关闭。
- 本次未重新进行视觉、输入法或 macOS 26 现场验收；下列发布前门槛继续有效。

## 发布前剩余门槛

以下为首批实现时的历史门槛；其中“尚未发布/未执行”不表示当前发布状态。

- 当前没有可用 macOS 26 实机环境；本机 27 的构建/测试/窗口不代替 26 验收。
- Mac GUI 工具在读取窗口与下拉后，后续动作返回 `noWindowsAvailable`；未确认鼠标选择提交、循环导航、Esc 原文、IME 和屏幕边缘行为通过。不能用离屏 AXUnknown 推断产品角色错误，也不能靠手动设置 AXRole 伪造通过。
- VoiceOver 实际朗读顺序、输入法组合、AutoFill、减少透明度/动态效果、高对比、iPad 呈现与完整窄窗/独立窗口仍需现场验收；纯状态和布局测试不代替这些检查。
- 模板仍依赖已发布 0.4.1，未调用本轮新 API。组件发布后同步两套精确版本和默认接入示例，再验证远端消费；不能把本地示例通过解释为旧标签已提供新 API。
- ADBox 依赖边界与逐页迁移、领域组件抽取、稳定版本发布属于总方案后续阶段，尚未执行。本轮未提交、推送、发布或更新已安装 Skills。

## 0.8.0-beta.2 增量

新增公开字段壳 EFieldShell、支持原文和提示级别的 EToastMessage，以及 EComboBox 的可选双向焦点绑定与原生语义字号。EToastTitle 明确区分本地化资源和用户原文；直接读取旧 title 属性的消费者须适配枚举。

可选产品 EMacPlayground 单向依赖 EMacUI。目录覆盖 Design 层的可视组件，业务设置可在 ESheet 示例中打开。每项含直接编译的 fixture、双语约束说明与可复制源码。脚本检查源码和复制资源逐字一致，目录使用稳定 ID 和辅助功能标识。统一预览设置位于窗口顶部，切换组件保留。预览通过独立 NSHostingView 局部覆盖环境，宿主偏好由 `EThemeManager` 管理。接入与维护见 `apple/Sources/macOS/emac-playground/README.md`。

本机完整 SwiftPM 227 项通过；实际窗口验证了统一外观设置在切换组件后保留，深色只改变预览子树，具体操作与结果的辅助功能标识不再被祖先覆盖。基础库现场下拉验收仍有 CUA 超时边界，不宣称完整鼠标/IME/VoiceOver 矩阵通过。

ADBox 在自己的 MacUI 模块组合 Pro 动作、代理表单等项目展示；权益、设备操作、持久化与任务归属留在应用。开发工程单独链接 Playground 产品，正式基准工程不链接；iOS 的可选 `EIOSPlayground` 同理（见 `apple/Sources/iOS/edesign-kit-ios-playground/README.md`）。应用集成验证及数据保护证据由 ADBox 项目记录，基础库测试不代表业务页面已验收。
