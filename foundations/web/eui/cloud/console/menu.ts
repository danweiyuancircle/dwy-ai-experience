import { BarChart3, KeyRound, Layers, LayoutDashboard, ReceiptText, Settings } from 'lucide-vue-next'
import type { EAdminMenuItem } from '../../src/core'

/** 与用户控制台共享的一级入口及分组，业务路径不含 hash。 */
export const consoleMenu: EAdminMenuItem[] = [
  { title: '我的概览', url: '/dashboard', icon: LayoutDashboard },
  { title: '因子', url: 'group-factor', icon: Layers, children: [
    { title: '因子列表', url: '/factors/all' },
    { title: '因子产品包', url: '/factors' },
    { title: '我的订阅', url: '/factor-subscriptions' },
    { title: '因子看板', url: '/factor-board' },
  ] },
  { title: '用量统计', url: '/quota', icon: BarChart3 },
  { title: '账单详情', url: 'group-billing', icon: ReceiptText, children: [
    { title: '我的订单', url: '/orders' },
    { title: '流量使用明细', url: '/usage' },
  ] },
  { title: 'API Key', url: '/keys', icon: KeyRound },
  { title: '个人设置', url: '/settings', icon: Settings },
]
