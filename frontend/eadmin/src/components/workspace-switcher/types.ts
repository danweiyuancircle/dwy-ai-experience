/** 仅传可访问的空间，切换后由宿主隔离对应数据。 */
export interface EWorkspaceSwitcherProps {
  options: { value: string; label: string; disabled?: boolean }[]
  modelValue: string
}
