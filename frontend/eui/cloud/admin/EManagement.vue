<script setup lang="ts">
import { formatByteValue, humanToBytes } from '../../src/admin/config/model/bytes'
import { formatDuration } from '../../src/admin/config/model/human'
import {
  EAnnouncementManager, EConfigCenterPage, type AdminAnnouncement, type AnnouncementAdminApi,
  type ConfigCenterApi, type ConfigFieldRow, type ConfigGroupBrief,
} from '../../src/blue/management'

/** Cloud 和 Playground 共用的运营示例，数据只保留到当前实例卸载。 */
defineProps<{ section: 'announcements' | 'system-config' }>()

const now = new Date().toISOString()
const groups: ConfigGroupBrief[] = [
  {
    group_key: 'quota', group_title: '流量配额', group_description: '默认流量与预警阈值',
    group_purpose: '限制每日流量用量', group_scene: '成员使用数据接口', group_impact: '调整后按新额度计算可用流量',
    group_level: '基础设置', group_kind: '流量', level_sort: 1, kind_sort: 1, item_count: 2,
  },
  {
    group_key: 'account', group_title: '账号管理', group_description: '注册入口与账号审核',
    group_purpose: '控制新用户加入方式', group_scene: '创建账号', group_impact: '不影响已有账号登录',
    group_level: '基础设置', group_kind: '账号', level_sort: 1, kind_sort: 2, item_count: 2,
  },
  {
    group_key: 'system', group_title: '系统设置', group_description: '维护时间与通知内容',
    group_purpose: '安排系统维护', group_scene: '暂停对外服务', group_impact: '启用维护模式会暂停普通用户访问',
    group_level: '基础设置', group_kind: '运维', level_sort: 1, kind_sort: 3, item_count: 3, confirm_on_save: true,
  },
  {
    group_key: 'session', group_title: '登录会话', group_description: '管理会话时长',
    group_purpose: '控制登录有效期', group_scene: '成员登录', group_impact: '仅影响新会话',
    group_level: '安全', group_kind: '登录', level_sort: 2, kind_sort: 1, item_count: 1,
  },
]
const defaults = {
  min_value: null, max_value: null, max_length: null, enum_options: null, unit: '', required: true, updated_at: now,
}
const fields: ConfigFieldRow[] = [
  { ...defaults, group_key: 'quota', field_key: 'daily_bytes', label: '每日默认流量', help: '每位用户每天可用的基础额度',
    value_type: 'int', unit: '字节', value: humanToBytes(500, 'MB'), default_value: humanToBytes(200, 'MB'), min_value: 0, sort_order: 1 },
  { ...defaults, group_key: 'quota', field_key: 'warning', label: '预警阈值', help: '达到该用量比例后提醒用户',
    value_type: 'float', unit: '%', value: 85.5, default_value: 80, min_value: 0, max_value: 100, sort_order: 2 },
  { ...defaults, group_key: 'account', field_key: 'register', label: '开放注册', help: '允许新成员自助注册',
    value_type: 'bool', value: true, default_value: true, sort_order: 1 },
  { ...defaults, group_key: 'account', field_key: 'approval', label: '审核方式', help: '新账号的审核流程',
    value_type: 'enum', value: '自动通过', default_value: '人工审核', enum_options: ['自动通过', '人工审核'], sort_order: 2 },
  { ...defaults, group_key: 'system', field_key: 'maintenance', label: '维护模式', help: '维护期间仅管理员可访问',
    value_type: 'bool', value: false, default_value: false, sort_order: 1 },
  { ...defaults, group_key: 'system', field_key: 'date', label: '维护日期', help: '用于展示维护计划',
    value_type: 'string', unit: '日期', value: '2026-12-27', default_value: '2026-12-31', sort_order: 2 },
  { ...defaults, group_key: 'system', field_key: 'notice', label: '维护提示', help: '维护期间向用户展示的消息',
    value_type: 'string', value: '数据服务升级中', default_value: '系统维护中', max_length: 80, sort_order: 3 },
  { ...defaults, group_key: 'session', field_key: 'session_seconds', label: '有效期', help: '登录后保持会话的时长',
    value_type: 'int', unit: '秒', value: 3600, default_value: 1800, min_value: 300, max_value: 86400, sort_order: 1 },
]

function highlight({ label, value, unit }: ConfigFieldRow) {
  if (typeof value === 'boolean') return { label, text: value ? '开启' : '关闭' }
  if (typeof value === 'number' && unit === '字节') return { label, text: formatByteValue(value) }
  if (typeof value === 'number' && unit === '秒') return { label, text: formatDuration(value) }
  return { label, text: String(value) + (unit === '%' ? '%' : '') }
}

const config: ConfigCenterApi = {
  async fetchConfigGroups() {
    const items = groups.map(group => ({
      ...group, highlights: fields.filter(item => item.group_key === group.group_key).map(highlight),
    }))
    return { data: { items } }
  },
  async fetchConfigGroup(key) {
    const group = groups.find(item => item.group_key === key)!
    return { data: { ...group, items: fields.filter(item => item.group_key === key) } }
  },
  async updateConfigGroup(key, changes) {
    const updated = new Date().toISOString()
    for (const change of changes) {
      const field = fields.find(item => item.group_key === key && item.field_key === change.field_key)!
      field.value = change.value
      field.updated_at = updated
    }
    groups.find(item => item.group_key === key)!.updated_at = updated
  },
}

function initialWindow() {
  const day = new Date()
  const localDate = () => day.toLocaleDateString('sv-SE')
  const published_at = localDate()
  day.setDate(day.getDate() + 7)
  return { published_at, expired_at: localDate() }
}

let rows: AdminAnnouncement[] = [
  {
    uuid: '1', title: '因子产品包更新说明', content: '基本面精选产品包新增季度财务指标。', level: 'info',
    is_active: true, created_at: '2026-12-18T09:00:00', published_at: '2026-12-18T09:00:00', expired_at: '2026-12-31T23:59:59',
  },
  {
    uuid: '2', title: '数据服务维护通知', content: '周日凌晨 2 点至 3 点暂停数据导出。', level: 'maintenance',
    is_active: false, created_at: '2026-12-15T09:00:00', published_at: '2026-12-15T09:00:00', expired_at: '2026-12-27T23:59:59',
  },
]
let serial = rows.length
const announcements: AnnouncementAdminApi = {
  async fetchAnnouncements({ page, page_size }) {
    const items = rows.slice((page - 1) * page_size, page * page_size)
    return { data: { items, total: rows.length, page } }
  },
  async createAnnouncement(body) {
    rows.unshift({ ...body, uuid: String(++serial), is_active: true, created_at: new Date().toISOString() })
  },
  async updateAnnouncement(uuid, body) {
    rows = rows.map(row => row.uuid === uuid ? { ...row, ...body } : row)
  },
  async deactivateAnnouncement(uuid) { await announcements.updateAnnouncement(uuid, { is_active: false }) },
  async deleteAnnouncement(uuid) { rows = rows.filter(row => row.uuid !== uuid) },
}
</script>

<template>
  <EConfigCenterPage v-if="section === 'system-config'" :api="config" />
  <div v-else class="min-w-0 [&_table]:min-w-[836px]">
    <EAnnouncementManager :api="announcements" :initial-window="initialWindow" />
  </div>
</template>
