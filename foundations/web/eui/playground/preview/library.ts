/** 只索引 Blue 根入口的公开组件和消息函数，业务套件保留独立目录。 */
export const library = {
  '基础': {
    EToggle: '切换按钮', EToggleGroup: '切换组', EToggleGroupItem: '切换项',
    EViewToggle: '网格与列表切换',
    EButton: '按钮', EInput: '输入框', ELabel: '标签', EBadge: '徽标', EAvatar: '头像', ESeparator: '分隔线',
  },
  '表单': {
    EForm: '表单', EFormItem: '表单项', EFormDialog: '表单弹窗', ETextarea: '多行输入',
    ESelect: '下拉选择', EAutocomplete: '自动补全', ENumberField: '数字输入', EDatePicker: '日期选择',
    ETimePicker: '时间选择', ECheckbox: '复选框', ESwitch: '开关',
  },
  '数据展示': {
    ETable: '表格', EDataTable: '数据表格', EPagination: '分页', EExpandableText: '展开文本',
    EAccordion: '折叠面板', ETabs: '标签页', ESegmented: '分段单选', EEmpty: '空状态',
  },
  '反馈与浮层': {
    EAlert: '提示', ETooltip: '文字提示', EPopover: '弹出框', EDropdown: '下拉菜单',
    EDialog: '对话框', EConfirmDialog: '确认对话框', ESheet: '侧边抽屉',
    EProgress: '进度条', ESkeleton: '骨架屏', ESpinner: '加载指示',
  },
  '卡片': {
    ECard: '卡片', ECardHeader: '卡片头部', ECardTitle: '卡片标题', ECardDescription: '卡片描述',
    ECardGrid: '自适应卡片网格',
    ECardAction: '卡片操作', ECardContent: '卡片内容', ECardFooter: '卡片底部',
  },
  '布局与配置': {
    EMenu: '导航菜单',
    EPanel: '面板', EPageHeader: '页头', EAdminLayout: '后台布局', EAccountMenu: '账户菜单', EConfigProvider: '全局配置',
  },
  '消息函数': { useMessage: '消息提示', useMessageBox: '消息确认' },
}

export const entries = Object.entries(library).flatMap(([group, items]) =>
  Object.entries(items).map(([name, label]) => ({ name, label, group })))
