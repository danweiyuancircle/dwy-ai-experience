import { formShapes } from './formShapes'
import { feedbackShapes } from './feedbackShapes'

/** 首项是调试区默认值，概览与详情按同一顺序展示。 */
export const shapes: Record<string, string[]> = {
  ...formShapes,
  ...feedbackShapes,
  EToggle: ['默认', '描边'],
  EToggleGroup: ['单选', '多选'],
  EToggleGroupItem: ['可选', '禁用项'],
  EMenu: ['单层', '分组'],
  EButton: ['默认', '次要', '描边', '幽灵', '链接', '危险', '带图标', '图标按钮', '尺寸', '加载中', '禁用'],
  EBadge: ['默认', '次要', '描边', '危险', '带图标'],
  EAvatar: ['文字', '缩写', '尺寸'],
  ESeparator: ['垂直', '水平'],
  ETable: ['基础', '多选', '手机分行', '展开行', '加载中', '空数据'],
  EDataTable: ['搜索分页', '仅分页', '空数据'],
  EPagination: ['总条数', '简洁', '每页条数', '大量页码'],
  EExpandableText: ['长文本', '短文本'],
  EAccordion: ['可收起', '保持一项展开'],
  ETabs: ['按时间', '按状态'],
  ECard: ['完整卡片', '仅内容', '图文操作'],
  ECardHeader: ['标题与说明', '仅标题'],
  ECardTitle: ['文字标题', '带图标'],
  ECardDescription: ['简短说明', '多行说明'],
  ECardAction: ['状态徽标', '操作按钮'],
  ECardContent: ['文字', '统计指标'],
  ECardFooter: ['更新时间', '底部按钮'],
  EPanel: ['设置面板', '带操作', '仅内容'],
  EPageHeader: ['标题与说明', '仅标题', '带操作'],
  EAdminLayout: ['管理后台', '用户控制台'],
  EAccountMenu: ['多身份', '单身份'],
  EConfigProvider: ['简体中文', 'English'],
}
