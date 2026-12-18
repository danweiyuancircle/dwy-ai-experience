import { useState } from 'react'
import { EQuestionnaire } from '@dwydev/eui-react'

export default function ESurveyDemo() {
  const [answers, setAnswers] = useState<Record<string,string>>({})
  return <div className="grid w-full max-w-md gap-4">
    <EQuestionnaire value={answers} onChange={setAnswers} questions={[
      {key:'edition', label:'你更喜欢哪种形式？', options:[{label:'画册', value:'book'}, {label:'单幅作品', value:'print'}]},
      {key:'note', label:'还想看到哪些主题？'}
    ]}/>
    <p className="text-sm text-muted-foreground">已填写 {Object.values(answers).filter(Boolean).length} / 2</p>
  </div>
}
