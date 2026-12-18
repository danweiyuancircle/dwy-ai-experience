import { ENativeSelect } from '@dwydev/eui-react'

export default function ENativeSelectDemo() {
  const options = ['海岸', '山野', '城市'].map(value => ({label:value, value}))
  return <ENativeSelect aria-label="系列" options={options}/>
}
