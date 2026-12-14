/** 各行以 AND 组合。宿主按允许字段和运算符构建查询。 */
export interface FilterRule { field: string; operator: 'eq' | 'contains' | 'ne'; value: string }
/** fields 至少提供一个字段，presets 由宿主持久化。 */
export interface EAdvancedFilterProps {
  fields: { key: string; label: string }[]
  modelValue: FilterRule[]
  presets?: { label: string; rules: FilterRule[] }[]
}
