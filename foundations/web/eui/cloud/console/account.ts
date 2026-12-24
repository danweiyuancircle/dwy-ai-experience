import { ref } from 'vue'

/** 控制台与账户菜单共享本地演示数据，退出时恢复初始值。 */
const initial = { uuid: 'demo-10001', username: 'Cloud Demo', email: 'demo@example.invalid', created_at: '2026-10-24T12:00:00', has_password: true }
export const demoUser = ref({ ...initial })
export function resetDemoUser() { demoUser.value = { ...initial } }
export const demoRoles = [{ value: 'admin', label: '管理员' }, { value: 'user', label: '普通用户' }]
