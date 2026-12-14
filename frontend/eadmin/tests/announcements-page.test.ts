/**
 * 公告管理页：列表、行操作下拉、下架确认后状态改为已下架。
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'
import { EDropdown, EForm, EFormDialog, EInput, ETextarea } from '@dwydev/eui'
import type { DropdownMenuItem } from '@dwydev/eui'
import EAnnouncementManager from '../src/announcements/page/EAnnouncementManager.vue'

const { confirmMock } = vi.hoisted(() => ({
  confirmMock: vi.fn(),
}))

const api = {fetchAnnouncements: vi.fn(), updateAnnouncement: vi.fn(), deleteAnnouncement: vi.fn(), deactivateAnnouncement: vi.fn(), createAnnouncement: vi.fn()}
const { fetchAnnouncements, updateAnnouncement, deleteAnnouncement, deactivateAnnouncement, createAnnouncement } = api
const props = { api, initialWindow: () => ({ published_at: "2026-01-01", expired_at: "2026-02-01" }) }



vi.mock('@dwydev/eui', async () => {
  const actual = await vi.importActual<typeof import('@dwydev/eui')>('@dwydev/eui')
  return {
    ...actual,
    useMessage: () => ({ success: vi.fn(), error: vi.fn(), warning: vi.fn() }),
    useMessageBox: () => ({ confirm: confirmMock }),
  }
})

const listedRow = {
  uuid: 'a-1',
  title: '维护通知',
  content: '今晚维护',
  level: 'maintenance' as const,
  published_at: '2026-09-21T00:00:00',
  expired_at: '2026-09-22T00:00:00',
  is_active: true,
  created_at: '2026-09-21T00:00:00',
}

const inactiveRow = { ...listedRow, uuid: 'a-2', title: '已下架通知', is_active: false }

function listResponse(items: (typeof listedRow)[]) {
  return {
    data: {
      items,
      total: items.length,
      page: 1,
      page_size: 20,
    },
  } as never
}

/** 行操作收在 EDropdown 里，选中后走 select。 */
async function selectRowAction(wrapper: VueWrapper, key: string) {
  const dropdown = wrapper.findComponent(EDropdown)
  dropdown.vm.$emit('select', key)
  await flushPromises()
}

describe('EAnnouncementManager', () => {
  beforeEach(() => {
    confirmMock.mockReset()
    confirmMock.mockResolvedValue('cancel')
    vi.mocked(deactivateAnnouncement).mockReset()
    vi.mocked(deleteAnnouncement).mockReset()
    vi.mocked(fetchAnnouncements).mockReset()
    vi.mocked(createAnnouncement).mockReset()
    vi.mocked(fetchAnnouncements).mockResolvedValue(listResponse([listedRow]))
  })

  it('级别徽章按全局色区分，上架仍是绿', async () => {
    vi.mocked(fetchAnnouncements).mockResolvedValue(
      listResponse([
        { ...listedRow, uuid: 'info-1', title: '普通条', level: 'info' },
        { ...listedRow, uuid: 'warn-1', title: '警告条', level: 'warning' },
        { ...listedRow, uuid: 'maint-1', title: '维护条', level: 'maintenance' },
      ]),
    )
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    const badges = wrapper.findAll('[data-slot="badge"]')
    const byText = (label: string) => badges.find((badge) => badge.text() === label)
    expect(byText('普通')?.classes()).toContain('bg-secondary')
    expect(byText('警告')?.classes()).toContain('bg-warning')
    expect(byText('维护')?.classes()).toContain('bg-error-foreground')
    expect(badges.filter((badge) => badge.text() === '上架').length).toBe(3)
    expect(badges.filter((badge) => badge.text() === '上架')[0]?.classes()).toContain('bg-success')
  })

  it('渲染公告标题和新建按钮', async () => {
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    expect(fetchAnnouncements).toHaveBeenCalled()
    expect(wrapper.text()).toContain('维护通知')
    expect(wrapper.text()).toContain('新建公告')
  })

  it('弹层确认关联原生表单，点击只发布一次公告', async () => {
    vi.mocked(createAnnouncement).mockResolvedValue({} as never)
    const wrapper = mount(EAnnouncementManager, { props, attachTo: document.body })
    await flushPromises()
    await wrapper.findAll('button').find((button) => button.text() === '新建公告')!.trigger('click')
    await flushPromises()
    await wrapper.findComponent(EInput).get('input').setValue('新公告')
    await wrapper.findComponent(ETextarea).get('textarea').setValue('发布内容')
    const save = Array.from(document.querySelectorAll<HTMLButtonElement>('[data-slot="dialog-footer"] button'))
      .find((button) => button.textContent?.trim() === '保存')!
    expect(save.form).toBe(wrapper.findComponent(EForm).get('form').element)
    expect(save.type).toBe('submit')
    save.click()
    await flushPromises()
    await vi.waitFor(() => expect(createAnnouncement).toHaveBeenCalledOnce())
    expect(createAnnouncement).toHaveBeenCalledWith(expect.objectContaining({ title: '新公告', content: '发布内容' }))
    await vi.waitFor(() => expect(wrapper.findComponent(EFormDialog).props('open')).toBe(false))
    wrapper.unmount()
  })

  it('校验失败不发布，保存失败保留输入以便重试', async () => {
    vi.mocked(createAnnouncement).mockRejectedValue(new Error('保存失败'))
    const wrapper = mount(EAnnouncementManager, { props, attachTo: document.body })
    await flushPromises()
    await wrapper.findAll('button').find((button) => button.text() === '新建公告')!.trigger('click')
    await flushPromises()
    const save = () => wrapper.findComponent(EForm).get('form').trigger('submit')
    await save()
    await flushPromises()
    await vi.waitFor(() => expect(document.body.textContent).toContain('请输入标题'))
    expect(createAnnouncement).not.toHaveBeenCalled()
    await wrapper.findComponent(EInput).get('input').setValue('保留标题')
    await wrapper.findComponent(ETextarea).get('textarea').setValue('保留正文')
    await save()
    await flushPromises()
    await vi.waitFor(() => expect(createAnnouncement).toHaveBeenCalledOnce())
    expect(wrapper.findComponent(EInput).get('input').element.value).toBe('保留标题')
    expect(wrapper.findComponent(ETextarea).get('textarea').element.value).toBe('保留正文')
    wrapper.unmount()
  })

  it('上架行的操作菜单是编辑、下架', async () => {
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    // EDropdown 的 as-child 会盖掉子按钮的 data-slot，按按钮文案找触发器
    const trigger = wrapper.findAll('button').find((button) => button.text() === '操作')
    expect(trigger?.attributes('data-variant')).toBe('outline')
    const items = wrapper.findComponent(EDropdown).props('items') as DropdownMenuItem[]
    expect(items).toEqual([
      { key: 'edit', label: '编辑' },
      { key: 'deactivate', label: '下架' },
      { key: 'delete', label: '删除', divided: true, variant: 'destructive' },
    ])
  })

  it('已下架行的操作菜单给出上架和删除，不给出下架', async () => {
    vi.mocked(fetchAnnouncements).mockResolvedValue(listResponse([inactiveRow]))
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    const items = wrapper.findComponent(EDropdown).props('items') as DropdownMenuItem[]
    expect(items.map((item) => item.label)).toEqual(['编辑', '上架', '删除'])
    expect(items.find((item) => item.key === 'delete')).toMatchObject({ divided: true, variant: 'destructive' })
  })

  it('取消确认不调用下架接口且公告仍在', async () => {
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    await selectRowAction(wrapper, 'deactivate')
    expect(deactivateAnnouncement).not.toHaveBeenCalled()
    expect(wrapper.text()).toContain('维护通知')
  })

  it('确认下架后刷新列表，该条变为已下架', async () => {
    confirmMock.mockResolvedValue('confirm')
    vi.mocked(deactivateAnnouncement).mockResolvedValue({} as never)
    vi.mocked(fetchAnnouncements)
      .mockResolvedValueOnce(listResponse([listedRow]))
      .mockResolvedValueOnce(listResponse([{ ...listedRow, is_active: false }]))
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    await selectRowAction(wrapper, 'deactivate')
    expect(deactivateAnnouncement).toHaveBeenCalledWith('a-1')
    expect(wrapper.text()).toContain('已下架')
  })

  it('取消确认不调用删除接口且公告仍在', async () => {
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    await selectRowAction(wrapper, 'delete')
    expect(deleteAnnouncement).not.toHaveBeenCalled()
    expect(wrapper.text()).toContain('维护通知')
  })

  it('确认后调用删除接口且列表不再有该条', async () => {
    confirmMock.mockResolvedValue('confirm')
    vi.mocked(deleteAnnouncement).mockResolvedValue({} as never)
    vi.mocked(fetchAnnouncements)
      .mockResolvedValueOnce(listResponse([listedRow]))
      .mockResolvedValueOnce(listResponse([]))
    const wrapper = mount(EAnnouncementManager, { props })
    await flushPromises()
    await selectRowAction(wrapper, 'delete')
    expect(deleteAnnouncement).toHaveBeenCalledWith('a-1')
    expect(wrapper.text()).not.toContain('维护通知')
  })
})
