import { ETransfer } from '@dwydev/eui-react'

export default function ETransferDemo() {
  const options = ['潮汐', '暮色', '林间', '夏夜'].map(value => ({label:value,value}))
  return <div className="w-full max-w-xl overflow-auto">
    <ETransfer options={options} defaultValue={['暮色']}/>
  </div>
}
