/**
 * 复制文本到剪贴板（一次性调用，组件内和弹窗内均可用）
 * 没有 Clipboard API 时（如内网 HTTP 页面）改用 execCommand，此时应在点击等用户操作的处理函数中直接调用。
 * 浏览器拒绝写入时抛出 DOMException。若需组件内响应式状态，可用 useClipboard，
 * 但它默认不兼容 HTTP 页面，开启 legacy 后也不报告失败，弹窗内可能未实际写入
 * @param text 要复制的文本
 */
export async function copyText(text: string): Promise<void> {
  if (navigator.clipboard) {
    await navigator.clipboard.writeText(text)
    return
  }
  copyWithCommand(text)
}

// 直接在 copy 事件里写入，不插入临时 textarea：弹窗的焦点陷阱会抢走焦点，导致返回成功却复制了别的内容。
// 不用 VueUse 的 legacy 实现，原因同上，且它忽略复制失败。
function copyWithCommand(text: string): void {
  let copied = false
  const onCopy = (event: ClipboardEvent) => {
    event.clipboardData!.setData('text/plain', text)
    event.preventDefault()
    // 防止焦点所在元素（如代码编辑器）的 copy 处理改写内容。
    event.stopImmediatePropagation()
    copied = true
  }
  window.addEventListener('copy', onCopy, true)
  try {
    // 以事件是否处理为准：没有选区时 WebKit 写入成功也会返回 false。
    document.execCommand('copy')
    if (!copied) retryWithoutSelection()
  } finally {
    // 残留的监听会把本次内容（可能是密钥）写进用户之后的手动复制。
    window.removeEventListener('copy', onCopy, true)
  }
  if (!copied) throw new DOMException('浏览器未允许写入剪贴板', 'NotAllowedError')
}

// 焦点或选区停在密码框时浏览器拒绝 copy。Safari 点击按钮不转移焦点；
// Chrome 即使焦点已移到按钮，残留在密码框的选区也会阻止复制。
function retryWithoutSelection(): void {
  const active = document.activeElement
  const password = active instanceof HTMLInputElement && active.type === 'password' ? active : null
  // 焦点在普通文本框时选区不会阻止复制，清掉后 WebKit 也无法恢复框内选区。
  if (!password && (active instanceof HTMLTextAreaElement || (active instanceof HTMLInputElement && active.selectionStart !== null))) return
  const selection = document.getSelection()!
  const range = selection.rangeCount ? selection.getRangeAt(0) : null
  password?.blur()
  selection.removeAllRanges()
  try {
    document.execCommand('copy')
  } finally {
    if (range) selection.addRange(range)
    password?.focus({ preventScroll: true })
  }
}
