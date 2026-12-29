import type { Component } from 'vue'

/** 二级菜单。分组 url 仅作唯一标识，叶节点 url 为可直接打开的地址。 */
export interface EAdminMenuItem {
  title: string
  url: string
  icon?: Component
  children?: {
    title: string
    url: string
    /** 右侧辅助文本，不参与面包屑和页面标题。 */
    suffix?: string
  }[]
}
