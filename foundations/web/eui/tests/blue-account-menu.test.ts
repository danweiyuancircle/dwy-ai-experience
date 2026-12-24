import { flushPromises, mount } from '@vue/test-utils'
import { h } from 'vue'
import { expect, it, vi } from 'vitest'
import { EAccountMenu, EAdminLayout } from '../src/core'

const roles = [{ value: 'admin', label: '管理员' }, { value: 'user', label: '普通用户' }]

function account(count: number) {
  const onSwitchRole = vi.fn()
  const onSettings = vi.fn()
  const onLogout = vi.fn()
  const layout = mount(EAdminLayout, {
    attachTo: document.body,
    props: { title: 'Demo', home: '/', page: '首页', active: '/', menu: [] },
    slots: { footer: () => h(EAccountMenu, {
      name: 'Demo', roles: roles.slice(0, count), currentRole: 'admin', onSwitchRole, onSettings, onLogout,
    }) },
  })
  async function open() {
    await layout.get('[aria-label="账户菜单 · Demo"]').trigger('keydown', { key: 'Enter' })
    await flushPromises()
    return document.querySelector<HTMLElement>('[role=menu]')!
  }
  return { layout, open, onSwitchRole, onSettings, onLogout }
}

it('多身份标明当前选择，只通知宿主切换到其他身份', async () => {
  const { layout, open, onSwitchRole } = account(2)
  try {
    const menu = await open()
    const items = menu.querySelectorAll<HTMLElement>('[role=menuitemradio]')
    expect(items[0].getAttribute('aria-checked')).toBe('true')
    items[1].click()
    await flushPromises()
    expect(onSwitchRole.mock.calls).toEqual([['user']])
    expect(layout.get('[data-sidebar=footer]').text()).toContain('管理员')
  } finally { layout.unmount() }
})

it('单身份隐藏切换区，个人设置和退出分别触发', async () => {
  const { layout, open, onSettings, onLogout } = account(1)
  try {
    const menu = await open()
    expect(menu.textContent).not.toContain('切换身份')
    expect(menu.querySelector('[role=menuitemradio]')).toBeNull()
    menu.querySelectorAll<HTMLElement>('[role=menuitem]')[0].click()
    await flushPromises()
    expect(onSettings).toHaveBeenCalledOnce()
    expect(onLogout).not.toHaveBeenCalled()
    const reopened = await open()
    reopened.querySelectorAll<HTMLElement>('[role=menuitem]')[1].click()
    await flushPromises()
    expect(onLogout).toHaveBeenCalledOnce()
  } finally { layout.unmount() }
})
