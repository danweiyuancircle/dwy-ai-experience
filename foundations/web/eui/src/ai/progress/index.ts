export { default as EAIChainOfThought } from './EAIChainOfThought.vue'
export { default as EAIPlan } from './EAIPlan.vue'
export { default as EAIQueue } from './EAIQueue.vue'
export { default as EAITask } from './EAITask.vue'
export { default as EAISubagent } from './EAISubagent.vue'
export { default as EAIReasoning } from './EAIReasoning.vue'

/** 一条可公开展示的步骤，提供 detail 后可展开查看详情。 */
export interface EAIProgressStep {
  title: string
  status: 'pending' | 'running' | 'done' | 'error'
  detail?: string
}
