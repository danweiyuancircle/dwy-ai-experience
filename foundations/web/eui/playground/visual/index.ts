/** 仅进入示例时加载对应的可选依赖，目录索引可由 Node 直接读取。 */
export const visualExamples = [
  {
    title: '折线图', description: '对比两周的日活跃人数，观察缺失数据与零值的区别。',
    names: 'ELineChart', url: '#/play/visual/line', load: () => import('./ELineExample.vue'), source: () => import('./ELineExample.vue?raw'),
  },
  {
    title: '柱状图', description: '按地区比较新增与回访人数，切换统计周期。',
    names: 'EBarChart', url: '#/play/visual/bar', load: () => import('./EBarExample.vue'), source: () => import('./EBarExample.vue?raw'),
  },
  {
    title: '环形图', description: '按来源查看请求次数或传输流量，比较各渠道的占比。',
    names: 'EDonutChart', url: '#/play/visual/donut', load: () => import('./EDonutExample.vue'), source: () => import('./EDonutExample.vue?raw'),
  },
  {
    title: '列表动效', description: '调整任务顺序、完成任务或还原队列。动效跟随系统减少动态效果设置。',
    names: 'EMotionList', url: '#/play/visual/motion', load: () => import('./EMotionExample.vue'), source: () => import('./EMotionExample.vue?raw'),
  },
]
