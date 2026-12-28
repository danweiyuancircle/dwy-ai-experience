<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { ChevronDown, FileSpreadsheet, FileText, Trash2 } from 'lucide-vue-next'
import {
  EAlert, EButton, EConfirmDialog, EDialog, EDropdown, EEmpty, EPopover, EProgress,
  ESheet, ESkeleton, ESpinner, ETooltip, useMessage, useMessageBox, type DropdownMenuItem,
} from '../../src/core'

/** 按公开组件名展示一个反馈示例，尺寸和禁用状态应用于可用的触发按钮。 */
const props = defineProps<{ name: string; shape: string; disabled: boolean; size: 'sm' | 'default' | 'lg' }>()
const message = useMessage()
const box = useMessageBox()
const open = ref(false)
const result = ref('')
const sides = { 上方: 'top', 顶部: 'top', 下方: 'bottom', 底部: 'bottom', 左侧: 'left', 右侧: 'right' } as const
const side = computed(() => sides[props.shape as keyof typeof sides])
const progress = computed(() => props.shape === '未开始' ? 0 : props.shape === '已完成' ? 100 : 65)
const locked = computed(() => props.shape === '仅按钮关闭')
const danger = computed(() => props.shape === '危险操作')
const prompt = computed(() => {
  if (danger.value) return { title: '取消导出？', message: '当前进度将丢失。', type: 'error' as const, confirmText: '取消导出', cancelText: '继续导出' }
  if (props.shape === '仅提示') return { title: '导出说明', message: '单次最多导出 5,000 条记录。', confirmText: '知道了' }
  return { title: '继续导出？', message: '仅演示确认操作，不会修改数据。' }
})
const formats = computed<DropdownMenuItem[]>(() => {
  const icons = props.shape === '带图标'
  const items: DropdownMenuItem[] = [
    { key: 'csv', label: 'CSV', icon: icons ? FileText : undefined },
    { key: 'xlsx', label: 'Excel', icon: icons ? FileSpreadsheet : undefined, disabled: props.shape === '禁用选项' },
  ]
  if (props.shape === '分隔与危险项') items.push({ key: 'clear', label: '清除记录', divided: true, variant: 'destructive', icon: Trash2 })
  return items
})

watch([() => props.name, () => props.shape], () => {
  open.value = false
  result.value = ''
})

async function confirm() {
  const { title, message: text, ...options } = prompt.value
  const ask = props.shape === '仅提示' ? box.alert : box.confirm
  const answer = await ask(text, title, options)
  result.value = answer === 'confirm' ? '已确认' : '已取消'
}

function notify() {
  switch (props.shape) {
    case '信息': return message.info('导出任务已加入队列')
    case '警告': return message.warning('导出数量接近上限')
    case '错误': return message.error('文件生成失败，请重试')
    case '带操作': return message('导出任务已暂停', {
      action: { label: '继续', onClick: () => { result.value = '已选择继续' } },
    })
    default: return message.success('这是一条成功提示')
  }
}
</script>

<template>
  <EAlert v-if="name === 'EAlert' && shape === '错误'" variant="destructive" class="max-w-md" title="导出失败" description="未找到符合条件的记录，请调整筛选条件。" />
  <EAlert v-else-if="name === 'EAlert'" class="max-w-md" :title="shape === '仅正文' ? undefined : '导出范围'">
    仅包含当前筛选条件下的 24 条记录。
    <EButton v-if="shape === '带操作'" variant="outline" :size="size" :disabled="disabled" @click="result = '已选择重新筛选'">重新筛选</EButton>
  </EAlert>
  <template v-else-if="name === 'EDialog'">
    <EButton :size="size" :disabled="disabled" @click="open = true">打开对话框</EButton>
    <EDialog v-model:open="open" title="导出详情" description="共 24 条记录，文件格式为 CSV。"
      :max-width="shape === '宽对话框' ? 'min(48rem, 95vw)' : undefined" :show-close="!locked"
      :close-on-click-modal="!locked" :close-on-press-escape="!locked">
      <template #footer>
        <template v-if="shape === '自定义页脚'">
          <EButton variant="outline" @click="open = false">返回</EButton>
          <EButton @click="open = false; result = '已确认格式'">确认格式</EButton>
        </template>
        <EButton v-else @click="open = false">知道了</EButton>
      </template>
    </EDialog>
  </template>
  <template v-else-if="name === 'EConfirmDialog'">
    <EButton :size="size" :disabled="disabled" @click="open = true">{{ danger ? '取消导出' : '查看提示' }}</EButton>
    <EConfirmDialog v-model:open="open" v-bind="prompt" :alert-only="shape === '仅提示'"
      @confirm="result = danger ? '已取消导出' : '已确认'" @cancel="result = danger ? '继续导出' : '已取消'" />
  </template>
  <template v-else-if="name === 'ESheet'">
    <EButton :size="size" :disabled="disabled" @click="open = true">查看详情</EButton>
    <ESheet v-model:open="open" :side="side" title="导出详情" :aria-describedby="undefined">
      <p class="px-4 text-sm">成员列表 · 24 条记录 · CSV</p>
    </ESheet>
  </template>
  <EPopover v-else-if="name === 'EPopover'" v-model:open="open" :side="side">
    <template #trigger><EButton :size="size" :disabled="disabled" variant="outline">导出范围</EButton></template>
    <p class="text-sm">当前筛选结果共 24 条，包含所有分页。</p>
    <EButton v-if="shape === '带操作'" class="mt-3" @click="open = false; result = '已确认范围'">确认范围</EButton>
  </EPopover>
  <ETooltip v-else-if="name === 'ETooltip' && (shape === '单行省略' || shape === '两行省略')"
    overflow :lines="shape === '两行省略' ? 2 : 1" class="max-w-48" :disabled="disabled"
    content="导出当前筛选范围内的全部记录，包含每条记录的创建时间、负责人、执行结果和失败原因。" />
  <ETooltip v-else-if="name === 'ETooltip'" content="导出当前筛选的全部记录" :side="side" :disabled="disabled || shape === '禁用提示'">
    <EButton :size="size" :disabled="disabled" variant="outline" @click="message.info('演示模式不会生成文件')">导出</EButton>
  </ETooltip>
  <EDropdown v-else-if="name === 'EDropdown'" :items="formats" @select="key => result = '已选 ' + formats.find(item => item.key === key)?.label">
    <EButton :size="size" :disabled="disabled" variant="outline">文件格式<ChevronDown /></EButton>
  </EDropdown>
  <div v-else-if="name === 'EProgress'" class="flex w-full max-w-xs items-center gap-3 text-sm tabular-nums">
    <EProgress :model-value="progress" :class="{ 'h-1': shape === '细进度条' }" aria-label="导出进度" />{{ progress }}%
  </div>
  <div v-else-if="name === 'ESkeleton' && shape !== '头像与文字'" class="w-full max-w-xs space-y-2" role="status" aria-label="正在加载">
    <ESkeleton v-if="shape === '图片卡片'" class="aspect-video w-full" />
    <ESkeleton class="h-4 w-full" /><ESkeleton class="h-4 w-full" /><ESkeleton class="h-4 w-2/3" />
  </div>
  <div v-else-if="name === 'ESkeleton'" class="flex w-full max-w-xs items-center gap-4" role="status" aria-label="加载成员信息">
    <ESkeleton class="size-10 rounded-full" />
    <div class="flex-1 space-y-2"><ESkeleton class="h-4 w-2/3" /><ESkeleton class="h-3 w-full" /></div>
  </div>
  <EButton v-else-if="name === 'ESpinner' && shape === '按钮加载'" disabled :size="size"><ESpinner />导出中</EButton>
  <div v-else-if="name === 'ESpinner'" class="flex items-center gap-2 text-sm">
    <ESpinner aria-label="加载中" :class="{ sm: 'size-4', default: 'size-6', lg: 'size-8' }[size]" />
    <span v-if="shape === '带文字'">正在生成文件</span>
  </div>
  <EEmpty v-else-if="name === 'EEmpty'" title="暂无导出记录" :description="shape === '仅标题' ? undefined : '导出文件后，记录会显示在这里。'">
    <EButton v-if="shape === '带操作'" :size="size" :disabled="disabled" @click="result = '已选择新建导出'">新建导出</EButton>
  </EEmpty>
  <EButton v-else-if="name === 'useMessage'" :size="size" :disabled="disabled" @click="notify">显示消息</EButton>
  <EButton v-else-if="name === 'useMessageBox'" :size="size" :disabled="disabled" @click="confirm">请求确认</EButton>
  <span v-if="result" role="status" class="text-sm text-muted-foreground">{{ result }}</span>
</template>
