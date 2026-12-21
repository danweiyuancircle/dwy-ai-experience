/** 全树 key 唯一。空目录也提供 children。 */
export interface FileTreeEntry { key: string; label: string; children?: FileTreeEntry[] }
/** 文件单选，目录控制展开。 */
export interface EFileTreeProps { data: FileTreeEntry[]; modelValue?: string }
