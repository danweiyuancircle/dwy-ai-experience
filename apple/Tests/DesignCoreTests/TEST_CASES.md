# DesignCore 测试

运行：`swift test --filter DesignCoreTests`。

| 用例 | 边界 |
| --- | --- |
| `testReducedMotionDisablesEveryPresetAnimation` | 所有预设遵循系统减少动态效果，正常模式有动画 |
| `testSemanticPresetsReuseExistingMotionTokens` | 语义预设复用已有统一参数，不改变旧调用节奏 |
| `testReducedTransitionsKeepFadeAndRemoveMovement` | 轻位移在减少动态效果下变为纯淡入淡出 |
| `testPublicModifiersAndLegacyPressStyleRemainComposable` | 新公开修饰器与旧按压 API 可组合编译；系统减少动态效果环境是只读值，不伪造注入 |
| `ActionTaskTests.testRepeatedTriggerWhileRunningExecutesOnceAndResets` | 控件代管的异步操作执行中重复触发只执行一次，完成后可再次触发 |
| `ActionTaskTests.testCancelSignalsOperationAndStaysBusyUntilItReturns` | 离开界面发出取消；操作真正返回前保持忙碌，不提前复位 |
| `SharedFileTests.testWriteLoadsLazilyIntoIsolatedFileWithoutPathTraversal` | 分享文件在用户选目标后才生成内容；每次写入独立临时目录，文件名不能越出该目录 |
| `SharedFileTests.testLoadFailurePropagatesSoSystemCancelsShare` | 生成失败向系统抛出，由系统终止本次分享，不分享空文件 |
