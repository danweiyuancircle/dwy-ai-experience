# ELoadingSheet

ID: designkit.mac.loading-sheet
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## 用途
任务需要独占当前窗口时，在原生模态面板中显示进度。

## 能力
- 窗口模态 — `.eLoadingSheet` 在所属窗口上呈现，执行期间其他窗口仍可操作。
- 进度与取消 — 可度量的工作传入已校验的 `EProgressFraction`，其余工作显示不定进度。提供取消回调后，可点击取消或按 Esc。

## 参数、状态与约束
宿主在开始任务时打开面板，在成功、失败或取消清理完成后关闭。取消按钮向宿主发出请求。示例运行五秒定时任务，也可以提前取消。
