/** step 为 1–4。宿主完成校验后开启 ready，提交成功后主动切换到 4。 */
export interface EImportWizardProps {
  step: 1 | 2 | 3 | 4
  ready: boolean
  busy?: boolean
}
