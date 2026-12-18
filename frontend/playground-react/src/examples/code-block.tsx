import { ECodeBlock } from '@dwydev/eui-react'

export default function ECodeBlockDemo() {
  return <ECodeBlock language="json" code={JSON.stringify({title:'潮汐',year:2025},null,2)}/>
}
