# ELoading

ID: designkit.mac.loading
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## 用途
在任务所属区域显示加载状态，保留其他区域的交互。

## 能力
- 行内加载 — ELoading() 仅显示转圈，可传入本地化 Text 标题。
- 局部加载 — .eLoading 只禁用当前区域，取消按钮可选，降低透明度时改用实色。
- 窗口加载 — .eLoading(isLoading, title: title, scope: .window) 附着在当前窗口，支持 Esc 取消。点击演示进度可播放或暂停确定进度。

## 参数、状态与约束
任务结束后由调用方关闭。取消回调只发出请求，不表示清理已完成。
