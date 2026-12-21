import { computed, reactive, ref } from 'vue'
import type { ActivityEntry } from '@dwydev/eui/admin/components'

/** Playground 仅在当前页面会话保留示例，用邮箱作为空间内的唯一键。 */
export interface Member { name: string; email: string; department: string; status: string }
interface Space { label: string; members: Member[]; log: ActivityEntry[] }

const spaces = reactive<Record<string, Space>>({
  star: {
    label: '星河科技',
    members: ['张宇航', '李思琪', '王晨阳', '陈雨桐', '刘泽铭', '赵欣怡'].map((name, i) => ({
      name, email: 'user' + i + '@example.com', department: i < 3 ? '产品部' : '研发部', status: '正常',
    })),
    log: [],
  },
  studio: { label: '云端工作室', members: [], log: [] },
})
/** 列表与导入共用当前空间，切换不复制数据。 */
export const workspace = ref('star')
/** 示例中可切换的空间。 */
export const workspaces = Object.entries(spaces).map(([value, space]) => ({ value, label: space.label }))
/** 当前空间的数据与操作记录。 */
export const active = computed(() => spaces[workspace.value])

/** 只在内存操作完成后记一条记录。 */
export function record(action: string, before?: string, after?: string) {
  const log = active.value.log
  log.unshift({ id: log.length, actor: '当前用户', time: new Date().toLocaleString(), action, before, after })
}

/** 映射顺序为姓名、邮箱、部门。返回预览快照，确认前不修改空间成员。 */
export function validateMembers(existing: Member[], rows: string[][], width: number, mapped: number[], replace: boolean) {
  const members = new Map(existing.map(m => [m.email, m]))
  const accepted = new Set<string>()
  const errors: string[] = []
  const [n, e, d] = mapped
  rows.forEach((row, i) => {
    const email = row[e]?.toLowerCase()
    const previous = members.get(email)
    if (row.length !== width || !row[n] || !row[d] || !email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      errors.push('第 ' + (i + 2) + ' 行：字段缺失或邮箱格式异常')
    } else if (previous && !replace) {
      errors.push('第 ' + (i + 2) + ' 行：跳过重复邮箱')
    } else {
      const member: Member = { email, name: row[n], department: row[d], status: previous?.status ?? '正常' }
      members.set(email, member)
      accepted.add(email)
    }
  })
  return { members: [...members.values()], errors, count: accepted.size }
}
