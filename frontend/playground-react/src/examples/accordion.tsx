import { EAccordion } from '@dwydev/eui-react'

export default function EAccordionDemo() {
  return <EAccordion multiple defaultValue={['pack']} items={[
        {label:'如何包装？', value:'pack', content:'作品使用防潮纸和硬纸筒包装。'},
        {label:'何时发出？', value:'shipping', content:'通常在三个工作日内寄出。'}
      ]}/>
}
