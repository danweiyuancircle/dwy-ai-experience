/**
 * 复制文本到剪贴板（一次性调用，非组件场景用）
 * 注意：Clipboard API 仅在 HTTPS 或 localhost 下可用；若需组件内响应式状态与兼容性 fallback，请用 useClipboard
 * @param text 要复制的文本
 */
export async function copyText(text: string): Promise<void> {
  await navigator.clipboard.writeText(text)
}
