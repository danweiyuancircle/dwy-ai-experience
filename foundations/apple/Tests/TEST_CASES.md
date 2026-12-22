# 模板生成回归

## 权限模块

`ESharedKitTests` 的 10 项测试覆盖拒绝不再申请、跨实例同范围请求合并、重复完成回调、limited/restricted/provisional/ephemeral/unknown/unsupported 保真、失败后可重试、预先取消不触发请求、等待期间取消不能返回成功、只写范围显式升级、文件 scope 异常释放与容器 URL 不需 scope，以及随包 MIT 声明。

`LocalNetworkAccessTests` 覆盖系统明确拒绝、首次弹框保活、握手中不被短超时结束、宽限期后拒绝、普通网络错误不误判、waiting/failed 下端口明确拒绝允许恢复、未知网络失败不触发重试、取消与无效端口。

`EMacSystemTests` 的 5 项测试覆盖 FDA/本地网络无法宣称全局已授权、原生受限和只写状态保留、仅引导项不伪造申请成功、同控制器切换权限关闭旧悬浮引导、设置跳转失败关闭引导并清空当前页。打开设置被注入函数替代，不操作真实系统设置。

`EIosPermissionTests` 的 5 项测试在 iOS Simulator 验证按需产品可导入、范围 id 不混用、缺失用途文案先报错、生物识别拒绝空白 reason、provisional 通知可显式升级，以及 whenInUse 到 always 升级在授权不变时不永久等待。定位 manager 与文案校验注入测试实现，不实际触发授权。

根目录执行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter Permission`；iOS 需在包含权限测试的 Xcode scheme 中运行 `ESharedKitTests` 与 `EIosPermissionTests`。macOS 条件编译通过不代表 iOS 测试已运行。本机验证覆盖 macOS 测试和 iOS 26 部署目标的模拟器及设备 SDK 编译；真实系统弹框、设置跳转、VoiceOver 和签名沙盒仍需宿主验收。

## 四层模板与架构检查

Mac 模板固定消费当前版本的 `EMacKit`。设置回归覆盖标准分类顺序与开发者分类的构建条件；快捷键回归覆盖原生录制的字符转换与冲突预检；购买回归覆盖月、年、买断商品的实时可购买状态和隐藏商品的恢复。

从统一仓库根执行 `APPLE_TEMPLATE_TOOL_TESTS=1 python3 -B -m unittest discover -s foundations/apple/Tests -p 'test_*.py'`，包含真实 XcodeGen 和生成物架构检查；不设该环境变量时只跳过该项工具集成测试。使用现有 Python 3、Swift 和 XcodeGen；原生 CLI 负责读取工程/清单，不解析远端依赖或执行真实购买。

| 用例 | 实际边界 |
| --- | --- |
| `test_ios_template_uses_four_layers` | 真实生成 ios 与单一产品核心包；确认版本、平台产品、根主题、目录替换和 UI 产品使用，不生成 macos 或空 Foundation。 |
| `test_macos_template_uses_four_layers` | 真实生成 macos 与产品核心；核对 macOS 26、arm64、产品链接与主题，不生成 ios。确认启动时初始化日志，设置页只接入一次 `EFileActions.logs(appName:)`，不保留手写导出、分享选择器或旧文案。 |
| `test_apple_template_shares_one_business_core` | 双端同时生成并引用同一产品核心；独立 Bundle Identifier，保留四层职责，不复制业务核心。 |
| `test_repository_root_override_locates_templates` | 显式传统一仓库根给 `--skeleton`，应找到 `foundations/apple/Templates`。 |
| `test_add_platform_preserves_existing_sources_and_version` | 从单端追加另一端，保留旧端源码和核心清单；新端沿用已有基础库版本，不覆盖已存在目标。 |
| `test_add_platform_rejects_existing_version_disagreement` | 既有平台与业务核心版本声明冲突时，在写入新平台前拒绝操作。 |
| `test_rejects_invalid_arguments_and_existing_destinations` | 无效平台、产品类型标识、Bundle Identifier、缺失参数和已有输出拒绝写入，不覆盖原内容。 |
| `test_ui_boundary_allows_only_registered_business_material` | 材质未登记拒绝；登记具体 BusinessUI 文件后通过，平台依赖检查不豁免，页面加入清单也不得放行。 |
| `test_generated_projects_include_business_ui_and_pass_architecture` | 真实 XcodeGen 生成，业务组件进入各端 Sources，并运行生成物架构检查。 |

`foundations/apple/Tests/test_architecture.py` 在临时生成物中注入实际越界；所有修改和锁文件均在临时目录，不读取或修改真实 App 的状态。

| 架构用例 | 实际边界 |
| --- | --- |
| `test_single_and_dual_platform_projects_pass` | 单端、双端的正常生成物通过检查。 |
| `test_core_cannot_import_ui`、`test_core_manifest_cannot_depend_on_ui` | 共享业务核心的源码 import 与 manifest UI 依赖均拒绝。 |
| `test_project_cannot_compile_other_platform_sources`、`test_project_cannot_compile_shared_package_sources` | App sources 不编译另一端或共享包源码。 |
| `test_app_cannot_link_other_platform_ui_product`、`test_app_cannot_reference_other_platform_package` | 平台 UI 产品和本地平台包不能跨端链接。 |
| `test_core_manifest_cannot_depend_on_mac_kit`、`test_mac_app_cannot_link_ios_kit` | 业务核心禁止平台依赖，macOS 不能链接 EIosKit。 |
| `test_platform_imports`、`test_core_does_not_reference_upper_layers` | 共享逻辑不引入界面框架，平台之间不交叉导入，Core 不反向引用上层。 |
| `test_business_ui_must_be_in_app_sources` | 有业务 UI 实现时必须进入本端 sources，不能只有目录。 |
| `test_excluded_business_ui_is_not_counted_as_compiled` | 真实 XcodeGen 排除业务组件后，检查器必须报告该文件漏编译；excludes 按 source 目录相对路径处理。 |
| `test_source_includes_do_not_hide_missing_business_ui` | XcodeGen 只包含指定文件时，未包含的业务组件不能被误判为已编译。 |
| `test_platform_sources_must_have_an_owner`、`test_platform_sources_can_be_compiled_by_app`、`test_platform_sources_can_be_compiled_by_package`、`test_platform_sources_cannot_be_compiled_twice` | 平台实现必须由 App 或 package 唯一收录；两种合法方式通过，漏编译与重复编译拒绝。 |
| `test_platform_target_can_be_transitively_linked` | App 经同包产品传递连接平台 target 时仍识别真实编译归属，不要求重复直接链接。 |
| `test_package_targets_cannot_compile_same_source` | 不同 package targets 不能重复收录同一 Swift 实现。 |
| `test_package_target_cannot_compile_other_platform` | package target 不能把另一端实现纳入源码。 |
| `test_versions_must_match_between_manifests_and_projects`、`test_apple_appkit_must_use_exact_version` | 同一外部依赖多处声明保持一致，AppleAppKit 必须精确锁定。 |
| `test_lock_version_must_match_exact_requirement`、`test_lock_version_must_fit_declared_range`、`test_same_locked_version_cannot_have_different_revisions` | 已有锁文件匹配声明；同版本的不同 revision 不得伪装一致。 |
| `test_foundation_target_name_is_rejected` | 拒绝与系统框架同名的 Foundation target。 |
| `test_comments_do_not_create_fake_ui_imports` | 注释中的 import 示例不误判为真实 UI 依赖。 |
| `test_missing_native_tool_is_not_reported_as_pass` | 缺失原生检查工具时明确失败，不能跳过后报告通过。 |

生成物 `ios/Tests/test_ui_boundary.py` 覆盖 UI 产品链接、业务包/工程版本一致、App 根主题、iOS 平台依赖与页面材质；BUSINESS_MATERIAL_SOURCES 只放行登记的具体业务组件，不豁免平台或页面。原生导航、toolbar/alert 与菜单项不被禁止。同功能包装、登记理由、同 target 的 Feature 互引和生命周期仍需语义审查；静态检查不替代 Swift 编译、实际交互、OAuth 或购买验收。

## 0.19.0 合包后的平台包用例

动效位于内部 `EIosKit`，由 `EMacKitTests/MotionTests.swift` 覆盖：

| 用例 | 边界 |
| --- | --- |
| `testReducedMotionDisablesEveryPresetAnimation` | 所有预设遵循系统减少动态效果，正常模式有动画 |
| `testSemanticPresetsReuseExistingMotionTokens` | 语义预设复用已有统一参数，不改变旧调用节奏 |
| `testReducedTransitionsKeepFadeAndRemoveMovement` | 轻位移在减少动态效果下变为纯淡入淡出 |
| `testPublicModifiersAndLegacyPressStyleRemainComposable` | 新公开修饰器与旧按压 API 可组合编译；系统减少动态效果环境是只读值，不伪造注入 |

| 用例 | 边界 |
| --- | --- |
| `EMacSystemTests.SystemMacTests.testFileDialogConfigurationPreservesDirectoryAndFileRestrictions` | `EFileDialog` 保留目录与文件类型限制（从 UI 包移入 EMacKit） |
| `EMacSystemTests.SystemMacTests.testFileDialogMultipleSelectionKeepsFileRestrictionsAndCancelsWithNoURLs` | 多选仍只允许指定类型文件，取消返回空数组 |
| `EMacSystemTests.SystemMacTests.testPasteboardCopyReplacesPreviousTypes` | `EPasteboard.copy` 替换剪贴板旧类型 |
| `EIosKitTests.AuthStringsTests.testLocalizedComponentCopyIsAvailableInBothLanguages` | 登录组件中英文案（含新增 “通过 Google 继续”）均可取到 |
| `ESocialSignInGoogleTests.testConfigurationRejectsMissingOrForeignIdentifiers` | Client ID 为空、过长、含空白或非 Google 后缀时拒绝；反向 URL scheme 正确 |
| `ESocialSignInGoogleTests.testProviderRequiresPresentationAnchorAndIgnoresForeignCallbacks` | 没有展示锚点时抛 `invalidConfiguration`，不唤起系统界面；外部 URL 不被当作回调处理 |

## 平台编译回归

iOS `IOSControlTests` 与 macOS `MacControlHostTests` 的 `testVerticalTextFieldGrowsForMultilineContent` 验证垂直输入在默认主题下可随多行文本增高。

macOS `MacControlHostTests.testPublicNativeSelectionAndMenuCompositionBuildInAHost` 同时挂载内联与单选按钮样式，验证可在原生宿主中布局。

macOS `MacControlHostTests.testLabelValueFormRowKeepsNativeSizing` 比较共享键值行和同内容原生表单行的宿主尺寸。`testTextFieldAccessoriesMatchesConvenienceFieldAndSupportsNativeAccessory` 覆盖明文、密码和附件。`testInputClearButtonTracksContentAndOptOut` 覆盖空值、非空值及隐藏清空按钮。

macOS `SystemMacTests` 的 `testMixedLocationPanelCanShowHiddenFilesAndTreatPackagesAsDirectories` 验证混合选择及显示规则，`testSavePanelKeepsSuggestedNameAndType` 验证保存名称和类型，`testCancelledDirectorySelectionDoesNotOpenPanel` 验证已取消任务提前结束。

macOS `MacControlHostTests.testFileSharingActionUsesTheProvidedTitleAndSkipsMissingSymbol` 验证系统分享动作保留调用方标题，图标缺失时不产生无效动作。

macOS `MacControlHostTests.testAppKitMenuCopiesInheritedItemsAndPreservesNativeAction` 验证原生菜单复制保留既有项目，追加项保留目标、操作、快捷键和图标。

iOS `IOSControlTests.testStandaloneIconActionsStaySquare` 检查星标、排序和图标菜单的等宽高及最小触点。

iOS `IOSControlTests.testCoolWhiteColorsAndSystemFallbacks` 验证冷白主题和系统动态色回退。`testAutomaticGlassAndAdaptiveAccent` 覆盖浅色蓝底白字、深色系统蓝，以及自动、内容、导航和浮动场景的操作层级策略。

iOS `IOSControlTests` 覆盖 Toast 紧凑尺寸、切换实色时尺寸保持、长文案换行和辅助字号。示例 UI 回归 `testFeedbackToastsDismissWithoutActions` 验证明暗主题下短反馈没有操作按钮并自动消失。

发布前在本机执行 `foundations/apple/scripts/verify-macos.sh` 和 `foundations/apple/scripts/verify-ios.sh`。核对模板回归、Swift 测试、macOS 26 arm64 编译以及每个 iOS 公开库的模拟器和真机 SDK 编译。iOS 目标清单排除 Mac 专属库与展示程序，交叉编译不代表设备交互通过。

## Mac 基础组件与 Playground

`MacControlHostTests` 验证原生搜索输入与清空、宿主字号与尺寸档、普通选择器与系统等宽以及语言选择限宽。`MacFoundationComponentsTests` 验证切换强调色时的前景对比度和状态色独立性。`EStatusMenuTests` 验证面板行高继承。

`HelpButtonTests` 覆盖上下文帮助按钮继承宿主图标尺寸。`EPlaygroundCatalogTests` 验证加载和任务进度共用 `EProgressView` 入口且移除旧 ID。`LoadingTests` 覆盖行内加载、局部百分比遮罩尺寸保持、不定进度、带取消的确定进度，以及任务状态变化时原生 sheet 挂载到所属窗口和解除。

`EStatusMenuTests` 覆盖真实菜单行的单行/双行高度、注入字号与悬停切换。`SettingsRowsTests` 同时装配带图标及省略图标的标准设置行。独立宿主手动验收入口见 `foundations/apple/Examples/MacControls/README.md`。

根 `swift test` 覆盖 `EMacKitTests` 与 `EMacPlaygroundTests`。前者验证主题/布局、公开字段壳与便利字段等价、原生 Combo 字号、可选焦点绑定、候选/标记文本与提交边界、Toast 原文、本地化、四种状态、自定义图标、同文案替换和旧计时器隔离，以及短提示自然收窄、长文案在限定宽度换行增高；后者验证全部 22 个可视组件目录、双语资源、复制源码与 fixture 逐字一致、检索、两种宽度与状态宿主布局、公开独立和项目入口。

`MacControlHostTests` 验证 Toast 随主题正文字号增高。窗口浮层测试在 AppKit 宿主截图中测量底部间距，并核对宿主仍保持原有尺寸。

macOS 统一目录测试覆盖工作区、指南、各能力入口解析，能力页离屏加载和离线资源。主题测试覆盖冷白浅色、深色系统蓝、增强对比、密度切换时品牌和字号保持不变。

`EPlaygroundCatalogTests` 另覆盖：每个组件的中英说明都含结构化“能力 / Capabilities”清单（至少 2 条、标题与说明非空、两种语言条数一致）；主题与令牌页的颜色、间距、圆角、控件尺寸全部读取注入的 `EControlTheme`（改主题值后令牌随之变化）；动态色在浅色/深色外观下分别解析为期望十六进制；启动参数 `--page`/`--appearance`/`--language`/`--scenario` 的解析与非法值回退。人工运行与截图用 `swift run --scratch-path /tmp/dwy-mac-build MacControlsGallery --page tokens --appearance dark`，截图不进入自动测试。

`MacTextStyleTests` 验证文本角色的字体与颜色解析到 `ETypography`/`ESemanticColors`、`tone` 覆盖角色颜色且 `.neutral` 不改变原色、注入更大正文字号后 `EText` 与 `.eText` 修饰的视图高度随之增大，并覆盖 `Text`、`LocalizedStringResource`、`verbatim` 三种初始化。

`MacFoundationComponentsTests` 检查浅色、深色及各自增加对比度的配色、文字与状态色对比度、标准字号和控件尺寸，以及应用强调色和悬停覆盖。另对照 AppKit 有效外观验证动态色解析，并渲染浅色、深色和自定义背景的共享卡片，检查实际像素。`MacControlHostTests` 用真实 AppKit Combo 验证应用的正文字号作用于原生编辑器，并核对 SwiftUI 字体映射。模板回归核对生成的 macOS 首页读取环境主题并由应用根注入 `.standard`。

## macOS 业务 UI

`swift test --filter EMacKitTests` 覆盖设置分类和 AppKit 宿主布局、字号持久化与主题覆盖、购买待批准和取消、恢复后单次回调、过期弹框结果隔离、帮助链接与分享文件边界、日志初始化与临时文件清理、快捷键冲突与注册失败保留原设置、评分冷却和同步状态。使用 `swift run MacBusinessGallery` 预览全部接入点。

`SupportTests.testDiagnosticShareIncludesOnlyProjectLogsAndEnvironment` 解压 ZIP，验证当前日志、轮转日志及诊断字段，排除其他日志和符号链接，检查空日志报错、原目录隔离与临时文件清理。

`SupportTests.testFeedbackSettingsShowOneRowOnlyWhenConfigured` 检查空配置隐藏入口，单渠道与多渠道占用同一行高度。

macOS 诊断分享手动验收。启动 `MacBusinessGallery`，确认通用文件仍有分享和另存为，日志区只有一个原生分享按钮。取消系统分享后应能再次打开。将诊断 ZIP 分享到测试目标并解压，核对当前应用日志和 `diagnostics.json` 中的应用名称、版本、构建号、macOS 版本、硬件型号、芯片及总内存。

`BusinessSettingsRowsTests` 验证信息、开关、菜单、导航四种设置行铺满给定宽度且高度合理，`EBusinessSettingsGroup` 只在行与行之间加分隔线，条件行不显示时不留下多余分隔线。

`StoreKitPurchaseEntitlementTests` 检查买断、续订到期、宽限期、撤销和升级的权益判断。真实商品和账号的端到端验证由消费 App 在沙盒及目标系统完成。

修改示例后运行 `python3 foundations/apple/Sources/macOS/eplayground/Scripts/sync-examples.py --check`。测试不连接设备、不写应用偏好；离屏宿主与回调测试不能替代真实 IME、VoiceOver、下拉鼠标和屏幕边缘验收。

## 双端意见反馈

- `FeedbackContactTests` 验证预设顺序和动作、自定义图片、邮件参数编码与收件人注入拦截、链接检查和复制目标。
- `IOSControlTests.testFeedbackCenterOnlyShowsConfiguredContacts` 验证空配置、默认和自定义标签。macOS 行高检查见 `SupportTests`。
- `IOSControlsUITests.testFeedbackChannelsAndCopyDismissal` 检查四个渠道的顺序、操作提示、整行复制关闭和再次打开。
- 两端模板测试检查 `.email(AppConfig.feedbackEmail)` 接入，移除模板自建邮件链接、发送函数和旧文案。
- 手动验收时，空数组应隐藏入口。配置多渠道后，分别在 Mac、iPad 检查 popover，在 iPhone 检查 sheet。核对显示顺序、一行一个动作、默认和自定义入口。复制后粘贴检查号码，打开链接核对目标，异步返回 nil 时不跳转。邮件检查应用名、版本和无日志附件，取消后仍能再次打开。macOS 设置和帮助页应使用相同渠道。

## 邮箱密码组件

`foundations/apple/Tests/ESharedKitTests/TEST_CASES.md` 记录HTTP和会话回归，`foundations/apple/Tests/ESharedKitTests/AuthFlowModelTests.swift` 记录表单状态测试。示例工程的 `foundations/apple/Examples/EmailPasswordAuth/Tests/AuthFlowUITests.swift` 验证真实模拟器首次呈现、注册/重置导航、输入错误提示，不发送真实邮件。

## Mac 页面组合回收

`MacPlatformHostTests` 覆盖系统对话框按钮顺序、危险操作不绑定 Return、取消 Escape、动态提交可用性、模态取消返回原生第二按钮码、目录/文件类型限制、取消返回 nil、工具窗口关闭与生命周期策略、公开共享内容宿主，以及 Settings 窗口挂载后采用统一缩放和标题栏。另验证侧栏防折叠只影响所属分栏项。执行 `swift test --filter MacPlatformHostTests`，6 项测试不执行真实文件操作。

Playground 目录新增 page-header、settings-page、item-row、sidebar-item、application-icon、progress-panel-content、reorderable-list、management-list-style；每项保留中英说明和与编译 fixture 完全相同的可复制源码。现有目录完整性、资源同步与双宽度布局测试覆盖这些入口；原生桥接可用 `EPlatformHostPreview()` 人工操作。

`MacRecoveredCompositionTests` 覆盖共享标准布局别名与主题角色一致、原生排序插入位置与越界/多选边界、注入页边距影响真实宿主测量、长设置行自然增高、本机应用 Logo 与缺失应用符号，以及空态、自定义图标、表单、侧栏和进度面板组合的公开入口编译与布局。执行 `swift test --filter MacRecoveredCompositionTests`。

这些组件统一使用 `EControlTheme`；业务页保留权益、文件操作、排序持久化和导航回调。离屏宿主测试不代替真实拖拽、VoiceOver、键盘焦点及目标系统界面验收。

## iOS 原生弹框

公开修饰符为 `.eAlert`，源码 `foundations/apple/Sources/iOS/ekit/Design/ESystemViews.swift`。独立宿主 `foundations/apple/Examples/IOSControls/IOSControlsApp.swift` 通过公开产品导入并挂载，`--dialogs-preview` 直接展示；用例位于 `foundations/apple/Examples/IOSControls/UITests/IOSControlsUITests.swift`。

| 用例 | 实际边界 |
|---|---|
| `testAlertDismissesAndCanReopenWithLocalizedText` | 中英文宿主资源在系统弹框显示，按钮关闭回写 false，关闭后可再次打开，保留真实截图 |
| `testConfirmCancelDoesNotPerformActionAndConfirmRunsOnce` | 呈现不执行回调；取消保留计数；危险确认每次增加一次，回写呈现绑定，关闭再开可继续确认 |
| `testErrorAlertPreservesRawMessageAndClearsBindingOnDismiss` | 初始 nil 不呈现；原文错误不做 key 查找；关闭清空绑定，相同错误可重新打开 |

按 `foundations/apple/Examples/IOSControls/README.md` 生成工程并运行 `IOSControlsUITests`；`swift test` 的 macOS 条件编译不能代表这些 iOS 弹框交互通过。测试不覆盖真实业务删除、异步请求成功、VoiceOver 朗读或多 scene 同时呈现。

## iOS Playground

`IOSControlTests.testLoadingFitsCompactAndFullPageHosts` 在辅助字号下加载紧凑和全屏容器并检查宿主尺寸。`IOSControlTests.testLoadingOverlayDoesNotResizeHost` 验证通用加载开关不改变容器尺寸，并覆盖无标题与带标题的行内加载。目录测试检查通用加载的中文检索和可复制用法。

`foundations/apple/Tests/EIOSPlaygroundTests/IOSPlaygroundCatalogTests.swift`，执行 `swift test --filter EIOSPlaygroundTests`。目录、文档、搜索、预览选项为平台无关代码，macOS 可执行；视图与 fixture 在 `#if os(iOS)`，这些测试不证明它们已编译或渲染。

| 用例 | 实际边界 |
|---|---|
| `testUnifiedPlaygroundSearchAndResources` | 中文组件与场景检索、离线指南及示例文件完整性 |
| `testStableIdentitiesAreUniqueAndNamespaced` | 35 个组件 id 唯一且为 `designkit.ios.*` |
| `testCatalogCoversEveryPublicIOSVisualComponent` | 扫描 `foundations/apple/Sources/iOS/ekit/UI/Design` 公开 E* `View`/`ViewModifier`，每个都有目录项，目录也无多余符号 |
| `testEveryComponentBelongsToExactlyOneNonEmptyCategory` | 每个组件仅属一个分类，分类非空且标题中英文完整 |
| `testDocumentationIsBilingualAndListsCapabilities` | 中英说明非空单行，至少 3 条能力、至少 1 条约束 |
| `testTextResolvesChineseOnlyForChineseLocales` | `zh*` 走中文，其他走英文 |
| `testSearchMatchesSymbolAndStableIDCaseInsensitively` | 符号/id 搜索不区分大小写 |
| `testTokensDestinationIsSearchableByThemeKeywords` | 主题/令牌页可用 theme/token/主题/令牌 检索 |
| `testChromeAndAppearanceTitlesAreBilingual` | 界面文案、外观选项中英文完整 |
| `testScenariosAlwaysStartNormalAndMatchFixtureParameters` | 首个状态为 normal，按组件提供 disabled/busy/invalid/empty |
| `testBundledExampleMatchesCompiledFixtureWithoutPlatformGuard` | 复制用示例资源与真实 fixture 逐字一致（去掉最外层 `#if os(iOS)`） |
| `testGuardStrippingOnlyRemovesOutermostWrapper` | 只去最外层平台守卫 |
| `testFixturesReferenceOnlyPublicEIosKitSymbols` | fixture 只引用公开 EIosKit 符号与自身组件 |
| `testPreviewOptionsInheritByDefaultAndResetRestoresDefaults` | 预览选项默认继承宿主，重置恢复默认 |

未自动覆盖：NavigationSplitView 在 iPhone/iPad 的折叠、预览渲染、`UIPasteboard` 复制、Dynamic Type、VoiceOver，需按 `foundations/apple/Examples/IOSControls/README.md` 运行 `IOSPlayground` 人工验收。

## EMacKit / EIosKit 动效

`foundations/apple/Tests/EMacKitTests/MotionTests.swift` 记录 4 项动效测试，执行 `swift test --filter MotionTests`。覆盖系统减少动态效果时禁用动画、语义预设复用既有节奏、位移转场降为淡入和公开修饰符/旧按压 API 编译兼容。双平台完整交互示例位于 `foundations/apple/Examples/Motion`；纯策略测试不代替系统设置、指针和触控验收。

## 0.20.0 按钮图标

- iOS 的 `testSymbolsShareSquareSlotsAndButtonGeometry` 检查五种符号的图标区域、渲染边界和按钮几何。
- iOS 的 `testBusySystemImageButtonKeepsItsSize` 检查图文按钮显示进度时的宽度与高度保持稳定。
- Mac 的 `testIconActionsUseTheSameButtonAndGlyphSlots` 和 `testSymbolInkFitsTheSameSquareWithoutStretching` 分别检查按钮尺寸，以及内容区、标题栏中图标的实际可见边界和居中。
