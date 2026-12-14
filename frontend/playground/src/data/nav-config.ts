import { adminExamples } from './admin-catalog'

export interface NavItem {
  name: string
  path: string
  /** 组件名和 API 别名，供全站搜索使用。 */
  keywords?: string
}

export interface NavCategory {
  title: string
  items: readonly NavItem[]
  /** 只在相应库内展开明细。 */
  scope?: string
}

export interface ModuleConfig {
  key: string
  label: string
  prefix: string
  categories: NavCategory[]
}

/** 侧栏、首页和搜索共用同一份前端目录。 */
export const libraries = [
  { name: 'EUI 组件', path: '/eui', description: '表单、表格与交互控件' },
  { name: 'EKit 工具', path: '/ekit', description: '请求、存储与数据格式化' },
  { name: 'EAdmin', path: '/eadmin', description: '后台布局、菜单与分页', keywords: 'createAdminShell defineAdminModule usePagedList confirmThen' },
  { name: 'EAuth', path: '/eauth', description: '管理员登录与会话', keywords: 'EAdminLogin createAdminAuthApi createAdminSession' },
] as const

/** 模板路径可在文档和完整后台之间切换。 */
export const templates = [
  { name: '列表页', path: '/admin/ops/users', keywords: 'ESelect EConfirmDialog 用户列表' },
  { name: '数据分析', path: '/admin/quota', keywords: 'ELineChart 用量统计' },
  { name: '设置页', path: '/admin/settings', keywords: 'EAvatar EFormDialog 个人设置' },
] as const

const sections: ModuleConfig[] = [
  {
    key: 'eui',
    label: 'EUI 组件',
    prefix: '/eui',
    categories: [
      {
        title: '开始 Getting Started',
        items: [
          { name: '组件概览', path: '/eui' },
          { name: '集成指南', path: '/eui/integration' },
          { name: 'ConfigProvider 全局配置', path: '/eui/config-provider' },
        ],
      },
      {
        title: '基础 Basic',
        items: [
          { name: 'Button 按钮', path: '/eui/button' },
          { name: 'ButtonGroup 按钮组', path: '/eui/button-group' },
          { name: 'Toggle 切换按钮', path: '/eui/toggle' },
          { name: 'ToggleGroup 切换按钮组', path: '/eui/toggle-group' },
          { name: 'Badge 徽标', path: '/eui/badge' },
          { name: 'Alert 提示', path: '/eui/alert' },
          { name: 'Card 卡片', path: '/eui/card' },
          { name: 'Avatar 头像', path: '/eui/avatar' },
          { name: 'Typography 排版', path: '/eui/typography' },
          { name: 'Kbd 键盘', path: '/eui/kbd' },
          { name: 'Separator 分隔线', path: '/eui/separator' },
          { name: 'Spinner 加载', path: '/eui/spinner' },
          { name: 'Motion 动效', path: '/eui/motion', keywords: 'ETransition' },
          { name: 'Empty 空状态', path: '/eui/empty' },
          { name: 'Label 标签', path: '/eui/label' },
          { name: 'AspectRatio 宽高比', path: '/eui/aspect-ratio' },
        ],
      },
      {
        title: '表单 Form',
        items: [
          { name: 'Input 输入框', path: '/eui/input' },
          { name: 'Textarea 文本域', path: '/eui/textarea' },
          { name: 'InputGroup 输入框组', path: '/eui/input-group' },
          { name: 'NumberField 数字输入', path: '/eui/number-field' },
          { name: 'PinInput 钉码输入', path: '/eui/pin-input' },

          { name: 'Mention 提及', path: '/eui/mention' },
          { name: 'Select 选择器', path: '/eui/select' },
          { name: 'NativeSelect 原生选择', path: '/eui/native-select' },
          { name: 'Combobox 组合框', path: '/eui/combobox' },
          { name: 'Autocomplete 自动完成', path: '/eui/autocomplete' },
          { name: 'Cascader 级联选择', path: '/eui/cascader' },
          { name: 'TreeSelect 树选择', path: '/eui/tree-select' },
          { name: 'ColorPicker 颜色选择', path: '/eui/color-picker' },
          { name: 'Checkbox 复选框', path: '/eui/checkbox' },
          { name: 'Radio 单选框', path: '/eui/radio' },
          { name: 'Switch 开关', path: '/eui/switch' },
          { name: 'Slider 滑块', path: '/eui/slider' },
          { name: 'Rate 评分', path: '/eui/rate' },
          { name: 'DatePicker 日期', path: '/eui/date-picker' },
          { name: 'TimePicker 时间', path: '/eui/time-picker' },
          { name: 'TagsInput 标签', path: '/eui/tags-input' },
          { name: 'Upload 上传', path: '/eui/upload' },
          { name: 'Field 字段容器', path: '/eui/field' },
          { name: 'Form 表单', path: '/eui/form', keywords: 'useFormField' },
        ],
      },
      {
        title: '数据展示 Data',
        items: [
          { name: 'Table 表格', path: '/eui/table' },
          { name: 'Charts 图表', path: '/eui/charts', keywords: 'ELineChart EBarChart EDonutChart' },

          { name: 'Descriptions 描述', path: '/eui/descriptions' },
          { name: 'Statistic 统计', path: '/eui/statistic' },
          { name: 'Timeline 时间线', path: '/eui/timeline' },
          { name: 'Tree 树形控件', path: '/eui/tree' },
          { name: 'Progress 进度条', path: '/eui/progress' },
          { name: 'Skeleton 骨架', path: '/eui/skeleton' },
          { name: 'Carousel 走马灯', path: '/eui/carousel' },
          { name: 'Item 列表项', path: '/eui/item' },
        ],
      },
      {
        title: '导航 Navigation',
        items: [
          { name: 'Tabs 标签页', path: '/eui/tabs' },
          { name: 'Menu 菜单', path: '/eui/menu' },
          { name: 'Menubar 菜单栏', path: '/eui/menubar' },
          { name: 'NavigationMenu 导航菜单', path: '/eui/navigation-menu' },
          { name: 'Breadcrumb 面包屑', path: '/eui/breadcrumb' },
          { name: 'Pagination 分页', path: '/eui/pagination' },
          { name: 'Dropdown 下拉菜单', path: '/eui/dropdown' },
          { name: 'Stepper 步骤条', path: '/eui/stepper' },
          { name: 'Command 命令面板', path: '/eui/command', keywords: 'useCommand' },
        ],
      },
      {
        title: '反馈 Feedback',
        items: [
          { name: 'Dialog 对话框', path: '/eui/dialog' },
          { name: 'Drawer 抽屉', path: '/eui/drawer' },
          { name: 'AlertDialog 警告对话框', path: '/eui/alert-dialog' },
          { name: 'Sheet 侧边面板', path: '/eui/sheet' },
          { name: 'Message 轻提示', path: '/eui/toast', keywords: 'useMessage useMessageBox useNotification' },
          { name: 'Tooltip 提示', path: '/eui/tooltip' },
          { name: 'Popover 气泡', path: '/eui/popover' },
          { name: 'HoverCard 悬浮卡片', path: '/eui/hover-card' },
          { name: 'ContextMenu 右键菜单', path: '/eui/context-menu' },
        ],
      },
      {
        title: '其他 Other',
        items: [
          { name: 'Accordion 手风琴', path: '/eui/accordion' },
          { name: 'Collapsible 折叠面板', path: '/eui/collapsible' },
          { name: 'Resizable 可调整面板', path: '/eui/resizable' },
          { name: 'ScrollArea 滚动区域', path: '/eui/scroll-area' },
          { name: 'InfiniteScroll 无限滚动', path: '/eui/infinite-scroll' },
          { name: 'Affix 固钉', path: '/eui/affix' },
          { name: 'Watermark 水印', path: '/eui/watermark' },
          { name: 'Image 图片', path: '/eui/image' },
          { name: 'Calendar 日历', path: '/eui/calendar' },
          { name: 'RangeCalendar 范围日历', path: '/eui/range-calendar' },
          { name: 'Transfer 穿梭框', path: '/eui/transfer' },
        ],
      },
      {
        title: '业务 Business',
        items: [
          { name: 'FormDialog 表单弹窗', path: '/eui/form-dialog' },
          { name: 'ConfirmDialog 确认弹窗', path: '/eui/confirm-dialog' },
          { name: 'AdminLayout 管理布局', path: '/eui/admin-layout' },
          { name: 'ECodeBlock 代码块', path: '/eui/code-block' },
          { name: 'ETrace 执行过程', path: '/eui/trace' },
          { name: 'EAttachment 附件', path: '/eui/attachment' },
          { name: 'EQuestionnaire 动态问卷', path: '/eui/questionnaire' },
          { name: 'EFileTree 文件树', path: '/eui/file-tree' },
        ],
      },
      {
        title: 'Blocks 模板',
        items: [
          { name: 'Login 居中卡片', path: '/eui/blocks/login-01' },
          { name: 'Login 双栏图片', path: '/eui/blocks/login-02' },
          { name: 'Login 卡片图片', path: '/eui/blocks/login-04' },
          { name: 'OTP 验证码', path: '/eui/blocks/otp-01' },
        ],
      },
    ],
  },
  {
    key: 'ekit',
    label: 'EKit 工具',
    prefix: '/ekit',
    categories: [
      {
        title: '模块',
        items: [
          { name: '工具概览', path: '/ekit' },
          { name: 'request 请求', path: '/ekit/request', keywords: 'createRequest SUCCESS_CODE tokenPlugin headerPlugin unwrapPlugin refreshTokenPlugin extractValidationErrors isApiBusinessError' },
          { name: 'storage 存储', path: '/ekit/storage', keywords: 'storage useStorage' },
          { name: 'validators 校验', path: '/ekit/validators', keywords: 'isPhone isEmail isIdCard isUrl isRequired minLength maxLength phoneSchema emailSchema idCardSchema urlSchema requiredSchema minLengthSchema maxLengthSchema' },
          { name: 'date 日期', path: '/ekit/date', keywords: 'now formatTimestamp formatInTimezone formatRelativeTime formatDate formatDateTime formatTime formatBy' },
          { name: 'hooks 组合式', path: '/ekit/hooks', keywords: 'useCountdown useDebounce useThrottle useWindowSize useMediaQuery useFormPersist DEFAULT_SENSITIVE_FIELDS useClickOutside useEventListener useIntersectionObserver useResizeObserver' },
          { name: '文件与复制', path: '/ekit/file', keywords: 'formatFileSize downloadFile saveBlob copyText useClipboard' },
          { name: '数据脱敏', path: '/ekit/masking', keywords: 'maskPhone maskEmail maskIdCard maskBankCard maskName maskAddress maskIp maskLicensePlate maskText' },
          { name: '查询参数', path: '/ekit/qs', keywords: 'parse stringify' },
          { name: 'Cookie', path: '/ekit/cookie', keywords: 'cookie useCookie' },
        ],
      },
    ],
  },
  {
    key: 'admin',
    label: 'Admin 骨架',
    prefix: '/admin',
    categories: [
      {
        title: '预览',
        items: [
          { name: '全屏控制台', path: '/admin/dashboard' },
          ...templates,
          { name: '套餐管理（子菜单）', path: '/admin/ops/plans' },
          { name: '成员管理', path: '/admin/ops/members' },
          { name: '数据导入', path: '/admin/ops/import' },
          { name: 'API Key', path: '/admin/keys' },
          { name: '配置中心', path: '/admin/config', keywords: 'confirmThen 分组设置' },
          { name: '状态与反馈', path: '/admin/feedback', keywords: '加载失败 重试 STATUS_TONE' },
          { name: '组件索引', path: '/admin/components', keywords: '管理组件 场景' },
        ],
      },
    ],
  },
  {
    key: 'eapi',
    label: 'EApi',
    prefix: '/eapi',
    categories: [
      {
        title: '模块',
        items: [
          { name: '概览', path: '/eapi' },
          { name: 'config 配置', path: '/eapi/config' },
          { name: 'database 数据库', path: '/eapi/database' },
          { name: 'security 安全', path: '/eapi/security' },
          { name: 'exceptions 异常', path: '/eapi/exceptions' },
          { name: 'response 响应', path: '/eapi/response' },
          { name: 'pagination 分页', path: '/eapi/pagination' },
          { name: 'cache 缓存', path: '/eapi/cache' },
          { name: 'dependencies 依赖', path: '/eapi/dependencies' },
          { name: 'logger 日志', path: '/eapi/logger' },
          { name: 'health 健康检查', path: '/eapi/health' },
          { name: 'masking 脱敏', path: '/eapi/masking' },
          { name: 'dt 时间工具', path: '/eapi/dt' },
          { name: 'tasks 异步任务', path: '/eapi/tasks' },
          { name: 'email 邮件 / 规范化', path: '/eapi/email' },
        ],
      },
    ],
  },
  {
    key: 'cli',
    label: 'CLI',
    prefix: '/cli',
    categories: [
      {
        title: '命令',
        items: [
          { name: '概览', path: '/cli' },
          { name: 'create-dwy', path: '/cli/create-dwy' },
        ],
      },
    ],
  },
  {
    key: 'claude',
    label: 'Claude Code',
    prefix: '/claude',
    categories: [
      {
        title: '概览',
        items: [
          { name: '概览', path: '/claude' },
        ],
      },
      {
        title: 'Skills',
        items: [
          { name: 'dwy-vue-appkit', path: '/claude/skills/dwy-vue-appkit' },
          { name: 'dwy-python-appkit', path: '/claude/skills/dwy-python-appkit' },
          { name: 'dwy-cli-sync-local', path: '/claude/skills/dwy-cli-sync-local' },
          { name: 'dwy-dev-qa', path: '/claude/skills/dwy-dev-qa' },
          { name: 'dwy-git-commit', path: '/claude/skills/dwy-git-commit' },
          { name: 'dwy-pentest', path: '/claude/skills/dwy-pentest' },
          { name: 'dwy-publish', path: '/claude/skills/dwy-publish' },
          { name: 'dwy-tech-stack', path: '/claude/skills/dwy-tech-stack' },
        ],
      },
      {
        title: 'Rules · 项目结构',
        items: [
          { name: 'dwy-project-structure', path: '/claude/rules/dwy-project-structure' },
        ],
      },
      {
        title: 'Rules · 开发流程与提交',
        items: [
          { name: 'dwy-code-craft', path: '/claude/rules/dwy-code-craft' },
          { name: 'dwy-tdd-development', path: '/claude/rules/dwy-tdd-development' },
        ],
      },
      {
        title: 'Rules · 安全',
        items: [
          { name: 'dwy-server-security', path: '/claude/rules/dwy-server-security' },
        ],
      },
      {
        title: 'Rules · 数据库与基础设施',
        items: [
          { name: 'dwy-db-migration', path: '/claude/rules/dwy-db-migration' },
          { name: 'dwy-postgres', path: '/claude/rules/dwy-postgres' },
          { name: 'dwy-redis', path: '/claude/rules/dwy-redis' },
        ],
      },
      {
        title: 'Rules · Python 后端',
        items: [
          { name: 'dwy-python-core', path: '/claude/rules/dwy-python-core' },
          { name: 'dwy-python-backend', path: '/claude/rules/dwy-python-backend' },
          { name: 'dwy-python-base-lib', path: '/claude/rules/dwy-python-base-lib' },
          { name: 'dwy-python-testing', path: '/claude/rules/dwy-python-testing' },
        ],
      },
      {
        title: 'Rules · Vue 前端',
        items: [
          { name: 'dwy-vue-core', path: '/claude/rules/dwy-vue-core' },
          { name: 'dwy-vue-base-lib', path: '/claude/rules/dwy-vue-base-lib' },
          { name: 'dwy-vue-pinia', path: '/claude/rules/dwy-vue-pinia' },
          { name: 'dwy-vue-testing', path: '/claude/rules/dwy-vue-testing' },
        ],
      },
      {
        title: 'Rules · Flutter 移动端',
        items: [
          { name: 'dwy-flutter-core', path: '/claude/rules/dwy-flutter-core' },
          { name: 'dwy-flutter-network', path: '/claude/rules/dwy-flutter-network' },
          { name: 'dwy-flutter-router', path: '/claude/rules/dwy-flutter-router' },
          { name: 'dwy-flutter-testing', path: '/claude/rules/dwy-flutter-testing' },
        ],
      },
      {
        title: 'Rules · 基础设施',
        items: [
          { name: 'dwy-docker-spec', path: '/claude/rules/dwy-docker-spec' },
        ],
      },
      {
        title: 'Hooks',
        items: [
          { name: 'pre-git-commit', path: '/claude/hooks/pre-git-commit-sensitive-check' },
        ],
      },
      {
        title: 'Settings',
        items: [
          { name: 'settings.json', path: '/claude/settings' },
        ],
      },
    ],
  },
]

/** 各库的侧栏与概览共享同一份目录。 */
export const libraryGroups = sections
  .filter(section => ['eui', 'ekit', 'admin'].includes(section.key))
  .flatMap(section => section.categories.map(category => ({
    scope: section.key === 'admin' ? '/eadmin' : section.prefix,
    title: category.title,
    items: category.items.filter(item => item.path !== section.prefix && item.path !== '/eui/integration'),
  })))

/** 文档目录按库展开，其他模块继续使用原有路由。 */
export const modules: ModuleConfig[] = [
  {
    key: 'frontend', label: '前端开发', prefix: '/',
    categories: [
      { title: '开始', items: [
        { name: '前端概览', path: '/' },
        { name: '快速开始', path: '/eui/integration' },
        { name: '设计系统', path: '/design', keywords: 'useTheme useConfigProvider useEuiMobile cn 主题' },
      ] },
      { title: '基础库', items: libraries },
      { title: '实践', items: [
        { name: '页面模板', path: '/templates' },
        { name: '业务场景', path: '/scenarios', keywords: '按日期筛选 套餐详情' },
        { name: '开发规范', path: '/guidelines' },
      ] },
      ...libraryGroups,
    ],
  },
  {
    key: 'management', label: '管理系统', prefix: '/eadmin',
    categories: [
      { title: '开始', items: [
        { name: '管理系统概览', path: '/eadmin' },
        { name: '完整后台', path: '/admin/dashboard' },
        { name: '全部组件', path: '/admin/components' },
      ] },
      ...adminExamples.map(example => ({
        title: example.group,
        items: Object.entries(example.components).map(([name, [label]]) => ({
          name: label, path: '/eadmin/' + name, keywords: name,
        })),
      })),
      { title: '集成示例', items: libraryGroups.filter(group => group.scope === '/eadmin')
        .flatMap(group => group.items).filter(item => !['/admin/dashboard', '/admin/components'].includes(item.path)) },
    ],
  },
  ...sections.filter(s => !['eui', 'ekit', 'admin'].includes(s.key)),
]

/** 管理组件文档独立展示，完整后台使用全屏预览。 */
export function getActiveModuleKey(path: string): string {
  return modules.find(m => m.prefix !== '/' && (path === m.prefix || path.startsWith(m.prefix + '/')))?.key ?? 'frontend'
}
