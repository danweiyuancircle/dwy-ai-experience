import { mount } from '@vue/test-utils'
import { h } from 'vue'
import { expect, it, vi } from 'vitest'
import { ECard, ECardAction, ECardContent, ECardHeader, ECardTitle } from '../src/core'
import ERecordProfile from '../src/admin/blocks/ERecordProfile.vue'
import { Card } from '../src/ui/card'

it('底层 Card 透传原生 title，只有 ECard 组合快捷标题与操作', async () => {
  const raw = mount(Card, { attrs: { title: '提示' } })
  expect(raw.attributes('title')).toBe('提示')
  expect(raw.find('h3').exists()).toBe(false)
  const click = vi.fn()
  const card = mount(ECard, {
    props: { title: '成员' },
    attrs: { class: 'shadow-none', id: 'team', onClick: click },
    slots: { default: '正文', action: '<button>新增</button>' },
  })
  expect(card.get('[data-slot="card-header"] h3').text()).toBe('成员')
  expect(card.get('button').text()).toBe('新增')
  expect(card.text()).toContain('正文')
  expect(card.attributes('id')).toBe('team')
  expect(card.classes()).toContain('shadow-none')
  await card.trigger('click')
  expect(click).toHaveBeenCalledOnce()
})

it('显式组合卡片时不插入额外标题行', () => {
  const card = mount(ECard, { slots: { default: () => [
    h(ECardHeader, () => [h(ECardTitle, () => '详情'), h(ECardAction, () => '操作')]),
    h(ECardContent, () => '正文'),
  ] } })
  expect(card.findAll('[data-slot="card-header"]')).toHaveLength(1)
  expect(card.text()).toBe('详情操作正文')
})

it('记录详情只展示一次标题', () => {
  const view = mount(ERecordProfile, { props: { title: '任务详情' } })
  expect(view.findAll('h3')).toHaveLength(1)
  expect(view.text()).toBe('任务详情')
})
