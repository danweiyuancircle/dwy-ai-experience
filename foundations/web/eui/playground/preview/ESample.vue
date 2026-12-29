<script setup lang="ts">
import { Check, Plus, FileText } from 'lucide-vue-next'
import { ref } from 'vue'
import {
  EButton, EBadge, EAvatar, ESeparator, ETable, EDataTable, EPagination, EAccordion, ETabs, ESegmented,
  EExpandableText, ECard, ECardHeader, ECardTitle, ECardDescription, ECardAction, ECardContent,
  ECardFooter, EPanel, EPageHeader, EConfigProvider, ESelect,
  EAccountMenu, EMenu, EToggle, EToggleGroup, EToggleGroupItem,
  EViewToggle, ECardGrid, ETooltip,
} from '../../src/core'
import EFormSample from './EFormSample.vue'
import EFeedbackSample from './EFeedbackSample.vue'
import { library } from './library'

const props = defineProps<{
  /** 形态由目录指定，切换时调用方按组件和形态重新挂载。 */
  name: string
  shape: string
  disabled: boolean
  size: 'sm' | 'default' | 'lg'
  loading: boolean
}>()
const page = ref(1)
const view = ref<'grid' | 'list'>(props.shape === '列表' ? 'list' : 'grid')
const tab = ref('first')
const channel = ref('all')
const menu = ref('members')
const roles = [{ value: 'user', label: '普通用户' }, { value: 'admin', label: '管理员' }]
const role = ref('user')
const accountAction = ref('')
const menuItems = [{ key: 'members', label: '成员' }, { key: 'roles', label: '角色' }]
const count = ref(0)
const locale = ref(props.shape === 'English' ? 'en-US' : 'zh-CN')
const pageSize = ref(10)
const expanded = ref([1])
const action = ref(false)
const variants = { 默认: 'default', 次要: 'secondary', 描边: 'outline', 危险: 'destructive' } as const
const badge = variants[props.shape as keyof typeof variants] ?? 'default'
const button = props.shape === '幽灵' ? 'ghost' : props.shape === '链接' ? 'link' : badge
const buttonSizes = ['xs','sm','default','lg'] as const
const sizes = ['sm','default','lg'] as const
const icons = ['icon-xs','icon-sm','icon','icon-lg'] as const
const rows = [{ id: 1, name: '设计组', members: 8 }, { id: 2, name: '技术组', members: 15 }, { id: 3, name: '运营组', members: 6 }]
const columns = [{ key: 'name', title: '团队' }, { key: 'members', title: '成员数', sortable: props.shape === '手机分行' }]
const orderedRows = ref(rows)
function sortMembers(key: string, order: 'asc' | 'desc' | null) {
  if (key === 'members') orderedRows.value = order ? [...rows].sort((a,b) => (a.members - b.members) * (order === 'asc' ? 1 : -1)) : rows
}
const selected = ref<number[]>([])
</script>

<template>
  <div class="flex w-full min-w-0 flex-wrap items-center justify-center gap-4" :data-sample="name">
    <EFormSample v-if="name in library.表单 || name === 'EInput' || name === 'ELabel'" :name :shape :disabled :size />
    <EFeedbackSample v-else-if="name in library.反馈与浮层 || name in library.消息函数 || name === 'EEmpty'" :name :shape :disabled :size />
    <div v-else-if="name === 'EAccountMenu'" class="w-full max-w-64">
      <div class="rounded-lg border bg-sidebar p-2 text-sidebar-foreground">
        <EAccountMenu name="Cloud Demo" email="demo@example.invalid" :current-role="role"
          :roles="shape === '单身份' ? roles.slice(0, 1) : roles"
          @switch-role="role = $event; accountAction = ''"
          @settings="accountAction = '已触发个人设置'" @logout="accountAction = '已触发退出登录，仅预览'" />
      </div>
      <p role="status" class="mt-2 text-sm text-muted-foreground">{{ accountAction }}</p>
    </div>
    <EMenu v-else-if="name === 'EMenu'" v-model="menu"
      :items="shape === '分组' ? [{ key: 'team', label: '团队', children: menuItems }] : menuItems" />
    <EToggle v-else-if="name === 'EToggle'" :variant="shape === '描边' ? 'outline' : 'default'">置顶</EToggle>
    <EToggleGroup v-else-if="name === 'EToggleGroup' || name === 'EToggleGroupItem'"
      :type="shape === '多选' ? 'multiple' : 'single'" variant="outline">
      <EToggleGroupItem value="pending">待办</EToggleGroupItem>
      <EToggleGroupItem value="done" :disabled="shape === '禁用项'">已完成</EToggleGroupItem>
    </EToggleGroup>
    <template v-else-if="name === 'EButton'">
      <template v-if="shape === '尺寸'">
        <EButton v-for="spec in buttonSizes" :key="spec" :size="spec" :disabled :loading @click="count++">{{ spec }}</EButton>
      </template>
      <template v-else-if="shape === '图标按钮'">
        <EButton v-for="spec in icons" :key="spec" :size="spec" :aria-label="'添加 ' + spec" :disabled :loading @click="count++"><Plus /></EButton>
      </template>
      <EButton v-else :variant="button" :disabled="disabled || shape === '禁用'" :loading="loading || shape === '加载中'" :size @click="count++">
        <Check v-if="shape === '带图标'" />{{ loading || shape === '加载中' ? '保存中' : shape === '危险' ? '删除' : '保存更改' }}
      </EButton>
      <span v-if="count" role="status" class="text-sm text-muted-foreground">点击 {{ count }} 次</span>
    </template>
    <template v-else-if="name === 'EBadge'">
      <EBadge :variant="badge"><Check v-if="shape === '带图标'" />{{ shape === '危险' ? '已过期' : '已发布' }}</EBadge>
    </template>
    <template v-else-if="name === 'EAvatar'">
      <template v-if="shape === '尺寸'"><EAvatar v-for="spec in sizes" :key="spec" fallback="林" :size="spec" /></template>
      <EAvatar v-else :fallback="shape === '缩写' ? 'JD' : '林'" :size />
    </template>
    <div v-else-if="name === 'ESeparator' && shape === '水平'" class="grid w-full gap-3 text-sm">项目<ESeparator />成员</div>
    <div v-else-if="name === 'ESeparator'" class="flex h-5 items-center gap-4 text-sm">项目<ESeparator orientation="vertical" />成员<ESeparator orientation="vertical" />权限</div>
    <ETable v-else-if="name === 'ETable'" v-model:selected-keys="selected" v-model:expanded-row-keys="expanded"
      :mobile-layout="shape === '手机分行' ? 'stack' : 'scroll'" :selectable="shape === '多选' || shape === '手机分行'" @sort="sortMembers" :expandable="shape === '展开行'" :loading="shape === '加载中'" :columns :data="shape === '空数据' ? [] : orderedRows">
      <template #expand="{ row }">{{ row.name }} · 共 {{ row.members }} 人</template>
    </ETable>
    <EDataTable v-else-if="name === 'EDataTable'" :columns="columns.map(c => ({ key: c.key, label: c.title }))" :rows="shape === '空数据' ? [] : rows" :page-size="2" :searchable="shape === '搜索分页'" />
    <EPagination v-else-if="name === 'EPagination'" v-model="page" :total="shape === '大量页码' ? 1000 : 60" v-model:page-size="pageSize" :page-sizes="[10,20,30]" @update:page-size="page = 1" :show-size-changer="shape === '每页条数'" :show-total="shape === '总条数'" />
    <EExpandableText v-else-if="name === 'EExpandableText' && shape === '短文本'" text="仅限团队成员查看。" />
    <EExpandableText v-else-if="name === 'EExpandableText'" class="max-w-64 text-sm" text="表格中超过两行的简介可以先显示摘要。点击展开即可查看完整内容，阅读结束后再收起，列表中其他记录的位置也会随之恢复。" />
    <EAccordion v-else-if="name === 'EAccordion'" class="w-full max-w-sm" :collapsible="shape === '可收起'" :default-value="shape === '可收起' ? undefined : 'members'" :items="[{key:'members',title:'如何添加成员？'},{key:'admin',title:'谁可以修改权限？'}]">
      <template #members>在成员管理里选择邀请成员。</template><template #admin>只有管理员可以调整角色。</template>
    </EAccordion>
    <ESegmented v-else-if="name === 'ESegmented'" v-model="channel" label="渠道"
      :options="shape === '带计数'
        ? [{ label: '全部', value: 'all', count: 12 }, { label: 'SDK', value: 'sdk', count: 12 }, { label: '网页', value: 'web', count: 0 }]
        : [{ label: '全部', value: 'all' }, { label: 'SDK', value: 'sdk' }, { label: '网页', value: 'web' }]" />
    <ETabs v-else-if="name === 'ETabs' && shape === '账单'" v-model="tab" :items="[{key:'first',label:'订单'},{key:'second',label:'用量'}]">
      <template #tab-first>已支付 3 笔订单</template><template #tab-second>本月已用 512 MB</template>
    </ETabs>
    <ETabs v-else-if="name === 'ETabs'" v-model="tab" :items="[{key:'first',label:'团队成员'},{key:'second',label:'角色权限'}]">
      <template #tab-first>团队共有 8 名成员</template><template #tab-second>管理员可邀请成员</template>
    </ETabs>
    <EViewToggle v-else-if="name === 'EViewToggle'" v-model="view" />
    <ECardGrid v-else-if="name === 'ECardGrid'" class="w-full">
      <ECard v-for="item in ['量价因子', '基础指标', '日内波动']" :key="item">
        <template #header><ECardTitle>{{ item }}</ECardTitle><EBadge variant="secondary">已发布</EBadge></template>
        <ETooltip overflow :lines="2" class="text-sm text-muted-foreground"
          :content="item + '每日收盘后更新，包含历史数据、计算说明和完整字段列表。订阅后可通过数据接口按交易日查询。'" />
        <template v-if="shape === '底部按钮'" #footer>
          <EButton size="sm" variant="outline" @click="accountAction = item">{{ accountAction === item ? '已选' : '选择' }}</EButton>
        </template>
      </ECard>
    </ECardGrid>
    <ECard v-else-if="name in library.卡片" class="w-full max-w-sm">
      <ECardHeader v-if="shape !== '仅内容'">
        <ECardTitle><FileText v-if="['带图标','图文操作'].includes(shape)" class="mr-2 inline size-4" />团队周报</ECardTitle>
        <ECardDescription v-if="shape !== '仅标题'">周一至周五<template v-if="shape === '多行说明'"><br />仅统计当前团队已完成的任务。</template></ECardDescription>
        <ECardAction v-if="shape !== '仅标题'"><EButton v-if="shape === '操作按钮'" size="sm" variant="outline" @click="action = !action">{{ action ? '已收藏' : '收藏' }}</EButton><EBadge v-else variant="secondary">已发布</EBadge></ECardAction>
      </ECardHeader>
      <ECardContent><strong v-if="shape === '统计指标'" class="text-2xl">36 / 40</strong><template v-else>本周共完成 36 项任务。</template></ECardContent>
      <ECardFooter v-if="shape !== '仅内容'" class="text-sm text-muted-foreground"><EButton v-if="['底部按钮','图文操作'].includes(shape)" @click="action = !action">{{ action ? '已订阅' : '订阅周报' }}</EButton><template v-else>更新于周五 18:00</template></ECardFooter>
    </ECard>
    <EPanel v-else-if="name === 'EPanel'" :title="shape !== '仅内容' ? '项目设置' : undefined" :description="shape !== '仅内容' ? '控制成员接收的通知' : undefined" class="w-full max-w-sm">
      <template v-if="shape === '带操作'" #action><EBadge>团队</EBadge></template>
      <EFormSample name="ESwitch" shape="开启" :disabled :size />
    </EPanel>
    <EPageHeader v-else-if="name === 'EPageHeader'" title="团队成员" :description="shape !== '仅标题' ? '共 12 位成员' : undefined" class="w-full">
      <EButton v-if="shape === '带操作'" @click="action = !action">{{ action ? '已关注' : '关注团队' }}</EButton>
    </EPageHeader>
    <iframe v-else-if="name === 'EAdminLayout'" class="h-96 w-full rounded-lg border" title="后台布局预览" loading="lazy" :src="shape === '管理后台' ? '/#/admin' : '/#/dashboard'" />
    <template v-else-if="name === 'EConfigProvider'">
      <ESelect v-model="locale" aria-label="语言" :options="[{label:'简体中文',value:'zh-CN'},{label:'English',value:'en-US'}]" />
      <EConfigProvider :locale>
        <EDataTable searchable :columns="[{ key: 'name', label: 'ID' }]" :rows="[]" />
      </EConfigProvider>
    </template>
  </div>
</template>
