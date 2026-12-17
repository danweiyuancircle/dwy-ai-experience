<!--
  控制台公告管理：仅 cloud admin。列表 + 新建/编辑 + 上架/下架 + 删除。
  用户顶栏读公开列表；本页看全量含未生效与已下架。下架后仍可再上架。
  删除从库中移除，确认后不可恢复。行操作用 EDropdown 收口。
-->
<script setup lang="ts">
import { computed, onMounted, ref, useId } from 'vue'
import type { AnnouncementAdminApi } from '..'
import { formatDateTime } from '../../../kit'

import { presenceClass, STATUS_TONE } from '../../../utils/status-tone'
import {
  EBadge,
  EButton,
  EDatePicker,
  EFormDialog,
  EDropdown,
  EForm,
  EFormItem,
  EInput,
  ESelect,
  ETextarea,
  useMessage,
  useMessageBox,
} from '../../../index'
import type { DropdownMenuItem, FormRule, TableColumn } from '../../../index'
import { confirmThen, DEFAULT_LIST_PAGE_SIZE, EPageTable } from '../../components'

import type { AdminAnnouncement, AnnouncementLevel, AnnouncementPayload } from '../model/types'

const props = defineProps<{
  /** 当前应用授权的公告管理操作。 */
  api: AnnouncementAdminApi
  /** 新建时按业务时区提供起止日期,格式为 YYYY-MM-DD。 */
  initialWindow: () => Pick<AnnouncementPayload, 'published_at' | 'expired_at'>
}>()

function announcementLevelClass(level: string) {
  if (level === 'warning') return STATUS_TONE.pending
  if (level === 'maintenance') return STATUS_TONE.error
  return STATUS_TONE.neutral
}

const TITLE_MAX = 100
const CONTENT_MAX = 5000
const pageSize = ref(DEFAULT_LIST_PAGE_SIZE)

const message = useMessage()
const messageBox = useMessageBox()

const items = ref<AdminAnnouncement[]>([])
const total = ref(0)
const page = ref(1)
const loading = ref(false)
const saving = ref(false)
const formOpen = ref(false)
const editing = ref<AdminAnnouncement | null>(null)
/** 关联弹层外部确认按钮，使点击和回车共用原生表单校验。 */
const formId = useId()

const levelOptions = [
  { label: '普通', value: 'info' },
  { label: '警告', value: 'warning' },
  { label: '维护', value: 'maintenance' },
]

const levelLabel: Record<AnnouncementLevel, string> = {
  info: '普通',
  warning: '警告',
  maintenance: '维护',
}

const form = ref({
  title: '',
  content: '',
  level: 'info' as AnnouncementLevel,
  published_at: '',
  expired_at: '',
})

const rules: Record<string, FormRule | FormRule[]> = {
  title: [
    { required: true, message: '请输入标题', trigger: 'blur' },
    { max: TITLE_MAX, message: `最多 ${TITLE_MAX} 字`, trigger: 'blur' },
  ],
  content: [
    { required: true, message: '请输入正文', trigger: 'blur' },
    { max: CONTENT_MAX, message: `最多 ${CONTENT_MAX} 字`, trigger: 'blur' },
  ],
  published_at: [{ required: true, message: '请选择生效日期', trigger: 'change' }],
  expired_at: [{ required: true, message: '请选择过期日期', trigger: 'change' }],
}

const columns: TableColumn[] = [
  { key: 'title', title: '标题', width: 220 },
  { key: 'level', title: '级别', width: 88 },
  { key: 'published_at', title: '生效', width: 176 },
  { key: 'expired_at', title: '过期', width: 176 },
  { key: 'is_active', title: '状态', width: 88 },
  { key: 'actions', title: '操作', width: 88 },
]

/**
 * 行操作菜单。上架中给出下架，已下架给出上架。删除与上下架隔开。
 * @param row 当前公告行
 */
function actionItems(row: AdminAnnouncement): DropdownMenuItem[] {
  return [
    { key: 'edit', label: '编辑' },
    row.is_active
      ? { key: 'deactivate', label: '下架' }
      : { key: 'activate', label: '上架' },
    { key: 'delete', label: '删除', divided: true, variant: 'destructive' },
  ]
}

/**
 * 菜单选中后打开编辑，或走上下架、删除。
 * @param row 当前公告行
 * @param key 菜单项 key。枚举 ``{"edit", "activate", "deactivate", "delete"}``。示例：``"delete"``。
 */
function handleAction(row: AdminAnnouncement, key: string) {
  if (key === 'edit') openEdit(row)
  else if (key === 'activate') void handleActivate(row)
  else if (key === 'deactivate') void handleDeactivate(row)
  else if (key === 'delete') void handleDelete(row)
}

function datePart(value: string): string {
  return value.slice(0, 10)
}

function toStartIso(ymd: string): string {
  return `${ymd}T00:00:00`
}

function toEndIso(ymd: string): string {
  return `${ymd}T23:59:59`
}

async function load(nextPage = page.value) {
  loading.value = true
  try {
    const res = await props.api.fetchAnnouncements({ page: nextPage, page_size: pageSize.value })
    items.value = res.data.items ?? []
    total.value = res.data.total ?? 0
    page.value = res.data.page ?? nextPage
  } finally {
    loading.value = false
  }
}

function openCreate() {
  editing.value = null
  form.value = {
    title: '',
    content: '',
    level: 'info',
    ...props.initialWindow(),
  }
  formOpen.value = true
}

function openEdit(row: AdminAnnouncement) {
  editing.value = row
  form.value = {
    title: row.title,
    content: row.content,
    level: row.level,
    published_at: datePart(row.published_at),
    expired_at: datePart(row.expired_at),
  }
  formOpen.value = true
}

function buildPayload(): AnnouncementPayload {
  return {
    title: form.value.title,
    content: form.value.content,
    level: form.value.level,
    published_at: toStartIso(datePart(form.value.published_at)),
    expired_at: toEndIso(datePart(form.value.expired_at)),
  }
}

/** EForm 回车已完成校验；弹层确认也汇入此处，提交期间只允许一个请求。 */
async function saveAnnouncement() {
  if (saving.value) return
  saving.value = true
  try {
    if (editing.value) {
      await props.api.updateAnnouncement(editing.value.uuid, buildPayload())
      message.success('已保存')
    } else {
      await props.api.createAnnouncement(buildPayload())
      message.success('已发布')
    }
    formOpen.value = false
    await load()
  } catch {
    message.error('保存失败')
  } finally {
    saving.value = false
  }
}

async function handleDeactivate(row: AdminAnnouncement) {
  await confirmThen(messageBox, message, {
    message: `下架「${row.title}」？顶栏将不再展示。`,
    title: '下架公告',
    success: '已下架',
    failure: '下架失败',
    run: async () => {
      saving.value = true
      try {
        await props.api.deactivateAnnouncement(row.uuid)
        await load()
      } finally {
        saving.value = false
      }
    },
  })
}

function changePageSize(size: number) {
  pageSize.value = size
  void load(1)
}

async function handleDelete(row: AdminAnnouncement) {
  await confirmThen(messageBox, message, {
    message: `删除「${row.title}」？删除后不可恢复。`,
    title: '删除公告',
    success: '已删除',
    failure: '删除失败',
    run: async () => {
      saving.value = true
      try {
        await props.api.deleteAnnouncement(row.uuid)
        await load()
      } finally {
        saving.value = false
      }
    },
  })
}

async function handleActivate(row: AdminAnnouncement) {
  saving.value = true
  try {
    await props.api.updateAnnouncement(row.uuid, { is_active: true })
    message.success('已上架')
    await load()
  } catch {
    message.error('上架失败')
  } finally {
    saving.value = false
  }
}

const tableRows = computed(() => items.value)

onMounted(() => load(1))
</script>

<template>
  <EPageTable
    class="h-full p-1"
    table-class="table-fixed"
    :columns="columns"
    :data="tableRows"
    :loading="loading"
    row-key="uuid"
    :page="page"
    :page-size="pageSize"
    :total="total"
    :show-total="false"
    @update:page="(next: number) => void load(next)"
    @update:page-size="changePageSize"
  >
    <template #toolbar>
      <p class="text-sm text-muted-foreground">上架且在生效窗口内的公告会出现在用户顶栏。共 {{ total }} 条</p>
    </template>
    <template #actions>
      <EButton size="sm" @click="openCreate">新建公告</EButton>
    </template>
    <template #cell-level="{ value }">
      <EBadge variant="outline" :class="announcementLevelClass(String(value))" class="font-normal">
        {{ levelLabel[value as AnnouncementLevel] ?? value }}
      </EBadge>
    </template>
    <template #cell-published_at="{ value }">
      {{ value ? formatDateTime(String(value)) : '-' }}
    </template>
    <template #cell-expired_at="{ value }">
      {{ value ? formatDateTime(String(value)) : '-' }}
    </template>
    <template #cell-is_active="{ value }">
      <EBadge variant="outline" :class="presenceClass(Boolean(value))">{{ value ? '上架' : '已下架' }}</EBadge>
    </template>
    <template #cell-actions="{ row }">
      <EDropdown
        :items="actionItems(row as AdminAnnouncement)"
        align="end"
        @select="(key: string) => handleAction(row as AdminAnnouncement, key)"
      >
        <EButton size="sm" variant="outline">操作</EButton>
      </EDropdown>
    </template>
  </EPageTable>

  <EFormDialog
    v-model:open="formOpen"
    :title="editing ? '编辑公告' : '新建公告'"
    size="36rem"
    :loading="saving"
    confirm-text="保存"
    :form="formId"
  >
      <EForm :id="formId" :model="form" :rules="rules" :disabled="saving" label-position="top" class="space-y-2 p-1" @submit="saveAnnouncement">
        <EFormItem label="标题" prop="title" required>
          <EInput v-model="form.title" :maxlength="TITLE_MAX" placeholder="公告标题" />
        </EFormItem>
        <EFormItem label="级别" prop="level">
          <ESelect v-model="form.level" :options="levelOptions" />
        </EFormItem>
        <div class="grid grid-cols-2 gap-4">
          <EFormItem label="生效日期" prop="published_at" required>
            <EDatePicker v-model="form.published_at" placeholder="生效" />
          </EFormItem>
          <EFormItem label="过期日期" prop="expired_at" required>
            <EDatePicker v-model="form.expired_at" placeholder="过期" />
          </EFormItem>
        </div>
        <EFormItem label="正文" prop="content" required>
          <ETextarea v-model="form.content" :maxlength="CONTENT_MAX" show-word-limit :rows="5" placeholder="公告内容" />
        </EFormItem>
      </EForm>
  </EFormDialog>
</template>
