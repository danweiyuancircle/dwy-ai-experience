<script setup lang="ts">
import DemoBlock from '../components/DemoBlock.vue'
import ComponentDoc from '../components/ComponentDoc.vue'
import PropsTable from '../components/PropsTable.vue'
import SlotsTable from '../components/SlotsTable.vue'

const tocItems = [
  { id: 'usage', label: '使用场景' },
  { id: 'tooltip-basic', label: '基础用法' },
  { id: 'tooltip-overflow', label: '截断后阅读' },
  { id: 'tooltip-delay', label: '延迟显示' },
  { id: 'props', label: 'Props' },
  { id: 'slots', label: 'Slots' },
]

const propsData = [
  { name: 'content', type: 'string | number | null', default: '-', description: '普通提示传说明文字，overflow 模式传要显示的原文' },
  { name: 'overflow', type: 'boolean', default: 'false', description: '仅在原文实际截断时提供全文阅读' },
  { name: 'lines', type: '1 | 2', default: '1', description: 'overflow 模式下显示的最大行数' },
  { name: 'emptyText', type: 'string', default: '—', description: 'overflow 模式下的空值占位，不触发浮层' },
  { name: 'tooltipClass', type: 'string', default: '-', description: 'overflow 模式下阅读浮层的样式' },
  { name: 'side', type: "'top' | 'right' | 'bottom' | 'left'", default: "'top'", description: '弹出方向' },
  { name: 'sideOffset', type: 'number', default: '4', description: '与触发元素的间距（px）' },
  { name: 'delayDuration', type: 'number', default: '0', description: '普通提示悬停后延迟显示的时间（毫秒）' },
  { name: 'trigger', type: "'auto' | 'hover' | 'click'", default: "'auto'", description: '普通提示的打开方式。自动模式支持触屏点按和鼠标悬停' },
  { name: 'disabled', type: 'boolean', default: 'false', description: '是否禁用 Tooltip' },
  { name: 'class', type: 'string', default: '-', description: '普通提示中作用于浮层，overflow 模式下用于触发文字，可指定最大宽度' },
]

const slotsData = [
  { name: 'default', description: '普通提示的触发元素。overflow 模式直接显示 content，无需插槽。' },
]
</script>

<template>
  <ComponentDoc
    title="Tooltip 文字提示"
    description="ETooltip 可为控件提供辅助说明，也可以在文字截断时显示全文。"
    :toc-items="tocItems"
  >
    <section id="usage">
      <h2 class="text-lg font-semibold mb-3">使用场景</h2>
      <p class="text-muted-foreground text-sm leading-relaxed">按钮提示使用默认插槽。表格列和卡片简介使用 overflow，文字完整显示时不会增加键盘停靠点。</p>
    </section>

    <section id="tooltip-basic">
      <DemoBlock
        title="基础用法"
        description="悬停时显示简短提示文字"
        code='<ETooltip content="这是一条提示信息">
  <EButton>悬停查看提示</EButton>
</ETooltip>'
      >
        <div class="flex flex-wrap gap-3">
          <ETooltip content="这是顶部提示" side="top">
            <EButton variant="outline">顶部 Top</EButton>
          </ETooltip>
          <ETooltip content="这是底部提示" side="bottom">
            <EButton variant="outline">底部 Bottom</EButton>
          </ETooltip>
          <ETooltip content="这是左侧提示" side="left">
            <EButton variant="outline">左侧 Left</EButton>
          </ETooltip>
          <ETooltip content="这是右侧提示" side="right">
            <EButton variant="outline">右侧 Right</EButton>
          </ETooltip>
        </div>
      </DemoBlock>
    </section>

    <section id="tooltip-overflow">
      <DemoBlock
        title="截断后阅读"
        description="从 @dwydev/eui 导入 ETooltip。仅在文字超出时悬停或聚焦查看全文，点按固定后可选中复制。"
        code='<ETooltip overflow class="max-w-48" :content="row.name" />
<ETooltip overflow :lines="2" class="max-w-48" :content="row.description" />'
      >
        <div class="grid gap-4">
          <ETooltip overflow class="max-w-48" content="团队成员本月任务执行情况明细表" />
          <ETooltip overflow :lines="2" class="max-w-48" content="导出当前筛选范围内的全部记录，包含每条记录的创建时间、负责人、执行结果和失败原因。" />
        </div>
      </DemoBlock>
    </section>

    <section id="tooltip-delay">
      <DemoBlock
        title="延迟显示"
        description="通过 delayDuration 控制显示延迟（毫秒）"
        code='<ETooltip content="延迟 500ms 显示" :delayDuration="500">
  <EButton>延迟 Tooltip</EButton>
</ETooltip>'
      >
        <div class="flex gap-3">
          <ETooltip content="即时显示（0ms）" :delayDuration="0">
            <EButton variant="outline" size="sm">即时</EButton>
          </ETooltip>
          <ETooltip content="延迟 300ms 显示" :delayDuration="300">
            <EButton variant="outline" size="sm">300ms 延迟</EButton>
          </ETooltip>
          <ETooltip content="延迟 800ms 显示" :delayDuration="800">
            <EButton variant="outline" size="sm">800ms 延迟</EButton>
          </ETooltip>
        </div>
      </DemoBlock>
    </section>

    <section id="props">
      <h2 class="text-lg font-semibold mb-3">Tooltip Props</h2>
      <PropsTable :data="propsData" />
    </section>

    <section id="slots">
      <h2 class="text-lg font-semibold mb-3">Tooltip Slots</h2>
      <SlotsTable :data="slotsData" />
    </section>
  </ComponentDoc>
</template>
