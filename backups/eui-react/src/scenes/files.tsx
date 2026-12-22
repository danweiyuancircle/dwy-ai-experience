import { useId, useState, type ComponentProps } from 'react'
import { EInput } from '../controls'

/** 日期与时间使用本地字符串，清空时返回空字符串。 */
export type EPickerProps = Omit<ComponentProps<'input'>, 'type' | 'value' | 'defaultValue' | 'onChange'> & {
  value?: string
  defaultValue?: string
  onChange?: (value: string) => void
}

/** 按本地时间选取，精度由原生 step 属性控制。 */
export function ETimePicker({onChange, ...props}: EPickerProps) {
  return <EInput {...props} type="time" onChange={event => onChange?.(event.currentTarget.value)}/>
}

/** 每次选择替换文件列表，maxSize 单位为字节。文件类型仅作客户端提示，上传和服务端校验由应用负责。 */
export interface EUploadProps {
  accept?: string
  multiple?: boolean
  maxSize?: number
  disabled?: boolean
  label?: string
  onChange: (files: File[]) => void
}

/** 仅在通过类型和尺寸检查后交给调用方，不自动发起网络请求。 */
export function EUpload({accept, multiple, maxSize, disabled, label = '选择文件', onChange}: EUploadProps) {
  const id = useId()
  const [error, setError] = useState('')
  const [names, setNames] = useState<string[]>([])
  const formats = accept?.toLowerCase().split(',').map(item => item.trim()).filter(Boolean)
  return <div className="grid gap-2 text-sm">
    <label className="font-medium" htmlFor={id}>{label}</label>
    <input id={id} type="file" disabled={disabled} multiple={multiple} accept={accept}
      className="w-full rounded-md border border-input px-3 py-2 text-muted-foreground file:mr-2 file:font-medium file:text-foreground focus-visible:ring-2 focus-visible:ring-ring disabled:opacity-50"
      aria-describedby={id + '-rules'} onChange={event => {
        const files = Array.from(event.currentTarget.files ?? [])
        event.currentTarget.value = ''
        if (!files.length) return
        for (const file of files) {
          if (maxSize !== undefined && file.size > maxSize) {
            setError(file.name + ' 超出大小限制')
            return
          }
          if (formats?.length && !formats.some(format => {
            if (format.startsWith('.')) return file.name.toLowerCase().endsWith(format)
            if (format.endsWith('/*')) return file.type.startsWith(format.slice(0, -1))
            return file.type === format
          })) {
            setError(file.name + ' 格式不支持')
            return
          }
        }
        setError('')
        setNames(files.map(file => file.name))
        onChange(files)
      }}/>
    <div id={id + '-rules'} className="text-xs text-muted-foreground">
      {[accept, maxSize !== undefined && '单个文件上限 ' + maxSize + ' 字节'].filter(Boolean).join(' · ')}
    </div>
    {error && <span role="alert" className="text-destructive">{error}</span>}
    {names.length > 0 && <span className="break-all" role="status">{names.join('、')}</span>}
  </div>
}
