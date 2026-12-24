<!--
  控制台公告管理：仅 cloud admin。列表 + 新建/编辑 + 上架/下架 + 删除。
  用户顶栏读公开列表；本页看全量含未生效与已下架。下架后仍可再上架。
  删除从库中移除，确认后不可恢复。
-->
<script setup lang="ts">
import { computed, onMounted, ref, useId } from 'vue'
import type { AnnouncementAdminApi } from '../admin/announcements'
import { formatBy } from '../kit'

import { presenceClass, STATUS_TONE } from '../utils/status-tone'
import {
  EBadge,
  EButton,
  EDatePicker,
  EFormDialog,
  EForm,
  EFormItem,
  EInput,
  ESelect,
  ETextarea,
  useMessage,
  useMessageBox,
} from '../core/index'
import type { DropdownMenuItem } from '../components/dropdown/types'
import type { FormRule, TableColumn } from '../types'
import { confirmThen, DEFAULT_LIST_PAGE_SIZE, EPageTable, ERecordActions } from '../admin/blocks'

import type { AdminAnnouncement, AnnouncementLevel, AnnouncementPayload } from '../admin/announcements/model/types'

import { useBlueLocale } from '../core/locale'

const { t, locale } = useBlueLocale()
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

const levelLabel = computed<Record<AnnouncementLevel, string>>(() => ({
  info: t('普通', 'General'),
  warning: t('警告', 'Warning'),
  maintenance: t('维护', 'Maintenance'),
}))
const levelOptions = computed(() => Object.entries(levelLabel.value).map(([value, label]) => ({ label, value })))

const form = ref({
  title: '',
  content: '',
  level: 'info' as AnnouncementLevel,
  published_at: '',
  expired_at: '',
})

const rules = computed<Record<string, FormRule | FormRule[]>>(() => ({
  title: [
    { required: true, message: t('请输入标题', 'Enter a title'), trigger: 'blur' },
    { max: TITLE_MAX, message: t(`最多 ${TITLE_MAX} 字`, `Up to ${TITLE_MAX} characters`), trigger: 'blur' },
  ],
  content: [
    { required: true, message: t('请输入正文', 'Enter the announcement text'), trigger: 'blur' },
    { max: CONTENT_MAX, message: t(`最多 ${CONTENT_MAX} 字`, `Up to ${CONTENT_MAX} characters`), trigger: 'blur' },
  ],
  published_at: [{ required: true, message: t('请选择生效日期', 'Select a start date'), trigger: 'change' }],
  expired_at: [{ required: true, message: t('请选择过期日期', 'Select an end date'), trigger: 'change' }],
}))

const columns = computed<TableColumn[]>(() => [
  { key: 'title', title: t('标题', 'Title'), width: 220 },
  { key: 'level', title: t('级别', 'Level'), width: 88 },
  { key: 'published_at', title: t('生效', 'Starts'), width: 176 },
  { key: 'expired_at', title: t('过期', 'Expires'), width: 176 },
  { key: 'is_active', title: t('状态', 'Status'), width: 88 },
  { key: 'actions', title: t('操作', 'Actions'), width: 144 },
])

/**
 * 行操作菜单。上架中给出下架，已下架给出上架。删除与上下架隔开。
 * @param row 当前公告行
 */
function actionItems(row: AdminAnnouncement): DropdownMenuItem[] {
  return [
    row.is_active
      ? { key: 'deactivate', label: t('下架', 'Unpublish') }
      : { key: 'activate', label: t('上架', 'Publish') },
    { key: 'delete', label: t('删除', 'Delete'), divided: true, variant: 'destructive' },
  ]
}

/**
 * 上下架、删除保留在菜单中。
 * @param row 当前公告行
 * @param key 菜单项 key。
 */
function handleAction(row: AdminAnnouncement, key: string) {
  if (key === 'activate') void handleActivate(row)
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
      message.success(t('已保存', 'Saved'))
    } else {
      await props.api.createAnnouncement(buildPayload())
      message.success(t('已发布', 'Published'))
    }
    formOpen.value = false
    await load()
  } catch {
    message.error(t('保存失败', 'Failed to save'))
  } finally {
    saving.value = false
  }
}

async function handleDeactivate(row: AdminAnnouncement) {
  await confirmThen(messageBox, message, {
    message: t(`下架「${row.title}」？顶栏将不再展示。`, `Unpublish “${row.title}”? It will no longer appear in the header.`),
    title: t('下架公告', 'Unpublish announcement'),
    success: t('已下架', 'Unpublished'),
    failure: t('下架失败', 'Failed to unpublish'),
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
    message: t(`删除「${row.title}」？删除后不可恢复。`, `Delete “${row.title}”? This cannot be undone.`),
    title: t('删除公告', 'Delete announcement'),
    success: t('已删除', 'Deleted'),
    failure: t('删除失败', 'Failed to delete'),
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
    message.success(t('已上架', 'Published'))
    await load()
  } catch {
    message.error(t('上架失败', 'Failed to publish'))
  } finally {
    saving.value = false
  }
}

const tableRows = computed(() => items.value)

onMounted(() => load(1))
</script>


<template>
  <EPageTable :columns="columns" :data="tableRows" row-key="uuid" mobile-layout="stack" :loading="loading"
    :total="total" :page="page" :page-size="pageSize" :show-total="false"
    @update:page="load" @update:page-size="changePageSize">
    <template #toolbar>
      <p class="text-sm text-muted-foreground">{{ t('上架且在生效窗口内的公告会出现在用户顶栏。共', 'Published announcements appear in the header during their active period. Total:') }} {{ total.toLocaleString(locale) }}{{ t(' 条', '') }}</p>
    </template>
    <template #actions>
      <EButton size="sm" @click="openCreate">{{ t('新建公告', 'New announcement') }}</EButton>
    </template>
    <template #cell-level="{ value }">
      <EBadge variant="outline" :class="announcementLevelClass(String(value))">{{ levelLabel[value as AnnouncementLevel] ?? value }}</EBadge>
    </template>
    <template v-for="date in ['published_at', 'expired_at']" :key="date" #[`cell-${date}`]="{ value }">
      {{ value ? formatBy(String(value), t('YYYY-MM-DD HH:mm:ss', 'MM/DD/YYYY HH:mm:ss')) : '—' }}
    </template>
    <template #cell-is_active="{ value }">
      <EBadge variant="outline" :class="presenceClass(Boolean(value))">{{ value ? t('上架', 'Published') : t('已下架', 'Unpublished') }}</EBadge>
    </template>
    <template #cell-actions="{ row }">
      <ERecordActions v-slot="{ button }" :items="actionItems(row as AdminAnnouncement)" :disabled="saving || loading"
        :aria-label="t('更多操作：', 'More actions for ') + (row as AdminAnnouncement).title" @select="handleAction(row as AdminAnnouncement, $event)">
        <EButton v-bind="button" :disabled="saving || loading"
          :aria-label="t('编辑公告：', 'Edit announcement: ') + (row as AdminAnnouncement).title"
          @click="openEdit(row as AdminAnnouncement)">{{ t('编辑', 'Edit') }}</EButton>
      </ERecordActions>
    </template>
  </EPageTable>
  <EFormDialog v-model:open="formOpen" :title="editing ? t('编辑公告', 'Edit announcement') : t('新建公告', 'New announcement')" :form="formId" :loading="saving" :confirm-text="t('保存', 'Save')">
    <EForm :id="formId" :rules="rules" :model="form" :disabled="saving" class="max-h-[65vh] overflow-auto p-1" @submit="saveAnnouncement">
      <EFormItem :label="t('标题', 'Title')" prop="title" required>
        <EInput v-model="form.title" :placeholder="t('公告标题', 'Announcement title')" :maxlength="TITLE_MAX" />
      </EFormItem>
      <EFormItem :label="t('级别', 'Level')" prop="level">
        <ESelect v-model="form.level" :options="levelOptions" class="w-full" />
      </EFormItem>
      <div class="grid gap-3 sm:grid-cols-2">
        <EFormItem :label="t('生效日期', 'Start date')" prop="published_at" required><EDatePicker v-model="form.published_at" /></EFormItem>
        <EFormItem :label="t('过期日期', 'End date')" prop="expired_at" required><EDatePicker v-model="form.expired_at" /></EFormItem>
      </div>
      <EFormItem :label="t('正文', 'Content')" prop="content" required>
        <ETextarea v-model="form.content" :rows="6" :maxlength="CONTENT_MAX" :placeholder="t('请输入公告正文', 'Enter the announcement text')" />
      </EFormItem>
    </EForm>
  </EFormDialog>
</template>
