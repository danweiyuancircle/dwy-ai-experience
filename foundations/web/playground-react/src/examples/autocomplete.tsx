import { EAutocomplete } from '@dwydev/eui-react'

export default function EAutocompleteDemo() {
  const options = ['海岸', '山野', '城市'].map(value => ({label:value, value}))
  return <EAutocomplete aria-label="系列" options={options} placeholder="输入或选择系列"/>
}
