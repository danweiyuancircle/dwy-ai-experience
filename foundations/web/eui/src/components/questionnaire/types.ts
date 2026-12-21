/** key 为稳定答案键。有 options 时展示单选，否则为文本。 */
export interface Question { key: string; label: string; options?: { label: string; value: string }[] }
/** 当前步骤的问题。切换步骤时答案由宿主持有。 */
export interface EQuestionnaireProps { questions: Question[]; modelValue: Record<string, string | number> }
