/** 按页面加载补充演示，目录检索只读取元数据。 */
export const extraExamples = [
  {
    title: '团队概览', description: '切换统计周期，查看活跃人数和新增成员。从快捷入口进入成员管理。',
    names: 'EStatistic EMetricSection EOverviewCard EActionLinkCard',
    url: '#/play/extra/overview', load: () => import('./ETeamOverviewExample.vue'), source: () => import('./ETeamOverviewExample.vue?raw'),
  },
  {
    title: '工作空间与通知', description: '切换团队，分别调整周报订阅并查看操作记录。设置仅在本页生效。',
    names: 'EAccountSummary EWorkspaceSwitcher ESettingsRow EActivityLog',
    url: '#/play/extra/workspace', load: () => import('./EWorkspaceExample.vue'), source: () => import('./EWorkspaceExample.vue?raw'),
  },
  {
    title: '成员管理', description: '按团队或姓名筛选，调整列顺序，勾选成员后批量修改审核状态。',
    names: 'EAdvancedFilter EColumnSettings EBatchActionBar',
    url: '#/play/extra/members', load: () => import('./EMembersExample.vue'), source: () => import('./EMembersExample.vue?raw'),
  },
  {
    title: '成员导入', description: '用示例文件演练字段映射与校验，仅将有效记录导入本页。',
    names: 'EImportWizard', url: '#/play/extra/import', load: () => import('./EImportExample.vue'), source: () => import('./EImportExample.vue?raw'),
  },
  {
    title: '分步指南', description: '切换步骤，查看标题、正文与辅助说明的排版层级。',
    names: 'EStepper ETypography', url: '#/play/extra/guide', load: () => import('./EGuideExample.vue'), source: () => import('./EGuideExample.vue?raw'),
  },
]
