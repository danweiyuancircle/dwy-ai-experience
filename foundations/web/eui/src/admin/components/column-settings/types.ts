import type { TableColumn } from '../../../index'
/** columns 为完整初始列，v-model 为表格实际渲染列，key 必须唯一。 */
export interface EColumnSettingsProps { columns: TableColumn[]; modelValue?: TableColumn[] }
