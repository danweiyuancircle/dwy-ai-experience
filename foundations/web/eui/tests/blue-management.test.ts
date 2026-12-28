import { mount, flushPromises } from '@vue/test-utils'
import { h } from 'vue'
import { expect, it, vi } from 'vitest'
import { EConfigProvider } from '../src/core'
import { EAnnouncementManager, EConfigCenterPage, EConfigFieldControl } from '../src/management'

it('同一管理视图随语言切换，保留宿主内容与时长单位值，不重新请求', async () => {
  const fetchAnnouncements = vi.fn().mockResolvedValue({ data: {
    items: [{ uuid: 'demo', title: '维护公告', level: 'warning', is_active: true, published_at: '2026-04-03T12:30:05' }], total: 1,
  } })
  const fetchConfigGroups = vi.fn().mockResolvedValue({ data: {
    items: [{ group_key: 'test', group_title: '自定义配置', item_count: 1 }],
  } })
  const wrapper = mount(EConfigProvider, {
    slots: { default: () => [
      h(EAnnouncementManager, {
        api: { fetchAnnouncements, createAnnouncement: vi.fn(), updateAnnouncement: vi.fn(), deleteAnnouncement: vi.fn(), deactivateAnnouncement: vi.fn() },
        initialWindow: () => ({ published_at: '2026-01-01', expired_at: '2026-01-02' }),
      }),
      h(EConfigCenterPage, { api: { fetchConfigGroups, fetchConfigGroup: vi.fn(), updateConfigGroup: vi.fn() } }),
      h(EConfigFieldControl, { modelValue: 7200, spec: { kind: 'duration' } }),
    ] },
  })
  await flushPromises()
  expect(wrapper.text()).toContain('新建公告')
  expect(wrapper.text()).toContain('2026-04-03 12:30:05')
  expect(wrapper.text()).toContain('小时')
  await wrapper.setProps({ locale: 'en-US' })
  await flushPromises()
  for (const label of ['New announcement', 'Warning', 'Hours', '1 item', '自定义配置', '维护公告', '04/03/2026 12:30:05']) {
    expect(wrapper.text()).toContain(label)
  }
  expect(wrapper.find('[aria-label="Edit 自定义配置"]').exists()).toBe(true)
  expect(wrapper.get('input[type=number]').element).toHaveProperty('value', '2')
  await wrapper.setProps({ locale: 'zh-CN' })
  expect(wrapper.text()).toContain('警告')
  expect(wrapper.text()).toContain('小时')
  expect(fetchAnnouncements).toHaveBeenCalledOnce()
  expect(fetchConfigGroups).toHaveBeenCalledOnce()
  wrapper.unmount()
})

it('从秒换算到小时显示，编辑后回传秒', async () => {
  const wrapper = mount(EConfigFieldControl, { props: { modelValue: 7200, spec: { kind: 'duration' } } })
  expect(wrapper.get('input[type=number]').element).toHaveProperty('value', '2')
  await wrapper.get('input[type=number]').setValue('3')
  expect(wrapper.emitted('update:modelValue')?.at(-1)).toEqual([10800])
  wrapper.unmount()
})

it('换算后的最小值不偏移整小时步长，仍拒绝超出上下限的值', async () => {
  const wrapper = mount(EConfigFieldControl, { props: { modelValue: 3600, spec: { kind: 'duration', min: 300, max: 86400 } } })
  const input = wrapper.get<HTMLInputElement>('input[type=number]')
  await input.setValue('2')
  expect(input.element.checkValidity()).toBe(true)
  expect(wrapper.emitted('update:modelValue')?.at(-1)).toEqual([7200])
  await input.setValue('0')
  expect(input.element.validity.rangeUnderflow).toBe(true)
  await input.setValue('25')
  expect(input.element.validity.rangeOverflow).toBe(true)
  wrapper.unmount()
})

it('公告页加载列表且不自动执行写操作', async () => {
  const api = {
    fetchAnnouncements: vi.fn().mockResolvedValue({ data: { items: [{ uuid: 'one', title: '维护公告', level: 'warning', is_active: true }], total: 1 } }),
    createAnnouncement: vi.fn(), updateAnnouncement: vi.fn(), deleteAnnouncement: vi.fn(), deactivateAnnouncement: vi.fn(),
  }
  const wrapper = mount(EAnnouncementManager, { props: { api, initialWindow: () => ({ published_at: '2026-01-01', expired_at: '2026-01-02' }) } })
  await flushPromises()
  expect(wrapper.text()).toContain('维护公告')
  expect(wrapper.get('tbody [aria-label="编辑公告：维护公告"]').text()).toBe('编辑')
  expect(wrapper.get('tbody [aria-label="更多操作：维护公告"]').text()).toBe('更多')
  expect(wrapper.text()).toContain('新建公告')
  expect(api.createAnnouncement).not.toHaveBeenCalled()
  await wrapper.findAll('button').find(button => button.text() === '新建公告')!.trigger('click')
  await flushPromises()
  const save = document.body.querySelector<HTMLButtonElement>('button[type=submit][form]')!
  expect(save.form).toBeInstanceOf(HTMLFormElement)
  save.click()
  await vi.waitFor(() => expect(document.body.textContent).toContain('请输入标题'))
  expect(api.createAnnouncement).not.toHaveBeenCalled()
  const title = save.form!.querySelector<HTMLInputElement>('input[name=title]')!
  const content = save.form!.querySelector<HTMLTextAreaElement>('textarea')!
  title.value = '例行维护'
  content.value = '本周末进行维护'
  for (const input of [title, content]) input.dispatchEvent(new Event('input'))
  await flushPromises()
  save.click()
  await vi.waitFor(() => expect(api.createAnnouncement).toHaveBeenCalledOnce())
  expect(api.createAnnouncement).toHaveBeenCalledWith(expect.objectContaining({ title: title.value, content: content.value }))
  wrapper.unmount()
})

it('配置表一行一组，搜索高级配置不预取详情，编辑仅加载所选组', async () => {
  const group = { group_key: 'example', group_title: 'SDK 设置', item_count: 1 }
  const api = {
    fetchConfigGroups: vi.fn().mockResolvedValue({ data: { items: [
      group,
      { ...group, group_key: 'access', group_title: '访问设置', highlights: [{ label: '允许访问', text: 'Off' }] },
      { ...group, group_key: 'cache', group_title: '缓存', group_advanced: true },
    ] } }),
    fetchConfigGroup: vi.fn().mockResolvedValue({ data: { ...group, items: [] } }),
    updateConfigGroup: vi.fn(),
  }
  const wrapper = mount(EConfigCenterPage, { props: { api } })
  await flushPromises()
  expect(api.fetchConfigGroup).not.toHaveBeenCalled()
  expect(wrapper.findAll('tbody tr')).toHaveLength(3)
  const access = wrapper.findAll('tbody tr').find(row => row.text().includes('访问设置'))!
  expect(access.text()).toContain('允许访问')
  expect(access.text()).toContain('Off')
  expect(wrapper.find('[data-testid="config-advanced"]').exists()).toBe(false)
  const input = wrapper.get('input[placeholder="配置名称或分类"]')
  await input.setValue('缓存')
  await input.trigger('keydown.enter')
  expect(wrapper.findAll('tbody tr')).toHaveLength(1)
  expect(wrapper.get('[aria-label="编辑缓存"]').text()).toBe('编辑')
  expect(api.fetchConfigGroup).not.toHaveBeenCalled()
  await input.setValue('SDK')
  await input.trigger('keydown.enter')
  expect(wrapper.get('[aria-label="编辑SDK 设置"]').text()).toBe('编辑')
  await wrapper.get('[aria-label="编辑SDK 设置"]').trigger('click')
  expect(api.fetchConfigGroup).toHaveBeenCalledWith('example')
  await flushPromises()
  wrapper.unmount()
})
