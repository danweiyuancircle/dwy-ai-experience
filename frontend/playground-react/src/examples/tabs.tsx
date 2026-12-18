import { ETabs, EAccordion } from '@dwydev/eui-react'

export default function ETabsDemo() {
  return <div className="w-full max-w-md text-sm">
    <ETabs defaultValue="faq" items={[
      {label:'订购须知', value:'faq', content:<EAccordion multiple defaultValue={['pack']} items={[
        {label:'如何包装？', value:'pack', content:'作品使用防潮纸和硬纸筒包装。'},
        {label:'何时发出？', value:'shipping', content:'通常在三个工作日内寄出。'}
      ]}/>},
      {label:'保养说明', value:'care', content:<EAccordion defaultValue="sun" collapsible={false} items={[
        {label:'如何摆放？', value:'sun', content:'请避开潮湿环境和太阳直射。'},
        {label:'如何清洁？', value:'clean', content:'使用柔软干布轻拭外框。'}
      ]}/>}
    ]}/>
  </div>
}
