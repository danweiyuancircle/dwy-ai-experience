import { ERadio } from '@dwydev/eui-react'

export default function ERadioDemo() {
  return <ERadio aria-label="配送方式" options={[{label:'自取', value:'pickup'}, {label:'快递', value:'mail'}]} defaultValue="mail" />
}
