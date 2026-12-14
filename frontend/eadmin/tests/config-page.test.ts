/**
 * 配置中心：卡片打开组弹层。
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { EForm, EInput } from '@dwydev/eui'
import EConfigCenterPage from '../src/config/page/EConfigCenterPage.vue'

const { confirmMock } = vi.hoisted(() => ({ confirmMock: vi.fn() }))

const api = {fetchConfigGroups: vi.fn(), fetchConfigGroup: vi.fn(), updateConfigGroup: vi.fn()}
const { fetchConfigGroups, fetchConfigGroup, updateConfigGroup } = api
const props = { api }

vi.mock('@dwydev/eui', async () => {
  const actual = await vi.importActual<typeof import('@dwydev/eui')>('@dwydev/eui')
  return {
    ...actual,
    useMessage: () => ({ success: vi.fn(), error: vi.fn(), warning: vi.fn() }),
    useMessageBox: () => ({ confirm: confirmMock }),
  }
})

describe('EConfigCenterPage', () => {
  afterEach(() => {
    document.body.innerHTML = ''
  })

  beforeEach(() => {
    vi.clearAllMocks()
    confirmMock.mockReset()
    confirmMock.mockResolvedValue('cancel')
    vi.mocked(fetchConfigGroups).mockResolvedValue({
      data: {
        items: [
          {
            group_key: 'example.access',
            group_title: 'SDK 闸门',
            group_description: 'SDK 版本闸门',
            group_level: '接入',
            group_kind: 'SDK',
            level_sort: 10,
            kind_sort: 10,
            item_count: 2,
            group_advanced: false,
            confirm_on_save: true,
            updated_at: '2026-10-14T00:00:00',
            highlights: [{ label: '最低可用版本', text: '0.2.0' }],
            group_purpose: '卡住过旧 SDK，并下发初始化地址',
            group_scene: '发新版要强制升级，或预览/生产域名不同',
            group_impact: '版本过严，老客户端无法使用',
          },
          {
            group_key: 'export.estimate',
            group_title: '配额预估',
            group_description: '查询前先冻配额',
            group_level: '数据',
            group_kind: '预估',
            level_sort: 30,
            kind_sort: 30,
            item_count: 2,
            group_advanced: true,
            confirm_on_save: false,
            highlights: [{ label: '单行字节数', text: '70 字节/行' }],
            group_purpose: '先冻配额',
            group_scene: '预估偏差大时调',
            group_impact: '估高了会提前拒绝',
          },
        ],
      },
    } as never)
    vi.mocked(fetchConfigGroup).mockResolvedValue({
      data: {
        group_key: 'example.access',
        group_title: 'SDK 闸门',
        group_description: 'SDK 版本闸门',
        items: [
          {
            group_key: 'example.access',
            field_key: 'min_version',
            label: '最低可用版本',
            help: '低于此版本返回 426',
            value_type: 'string',
            value: '0.2.0',
            default_value: '0.0.1',
            min_value: null,
            max_value: null,
            max_length: 32,
            enum_options: null,
            unit: '',
            required: true,
            sort_order: 0,
            updated_at: '',
          },
        ],
      },
    } as never)
  })

  it('渲染配置组卡片', async () => {
    const wrapper = mount(EConfigCenterPage, { props })
    await flushPromises()
    expect(fetchConfigGroups).toHaveBeenCalled()
    expect(wrapper.text()).toContain('SDK 闸门')
    expect(wrapper.text()).toContain('0.2.0')
    expect(wrapper.text()).not.toContain('配额预估')
  })

  it('高级设置默认收着，点开才看见', async () => {
    const wrapper = mount(EConfigCenterPage, { props })
    await flushPromises()
    expect(wrapper.text()).toContain('高级设置（1）')
    await wrapper.get('[data-testid="config-advanced"]').trigger('click')
    expect(wrapper.text()).toContain('配额预估')
  })

  it('编辑弹层展示字段中文含义和场景', async () => {
    const wrapper = mount(EConfigCenterPage, { props, attachTo: document.body })
    await flushPromises()
    await wrapper.find('[data-testid="config-group-card"]').trigger('click')
    await flushPromises()
    const html = document.body.innerHTML
    expect(html).toContain('最低可用版本')
    expect(html).toContain('低于此版本返回 426')
    expect(html).toContain('场景')
    expect(html).toContain('发新版要强制升级，或预览/生产域名不同')
    expect(html).toContain('版本过严，老客户端无法使用')
    wrapper.unmount()
  })

  it('点击卡片拉取组内字段', async () => {
    const wrapper = mount(EConfigCenterPage, { props })
    await flushPromises()
    const card = wrapper.find('[data-testid="config-group-card"]')
    await card.trigger('click')
    await flushPromises()
    expect(fetchConfigGroup).toHaveBeenCalledWith('example.access')
  })

  it('恢复默认操作与保存取消共用表单弹层，确认期间重复保存只弹一次', async () => {
    let finishConfirm!: (value: string) => void
    confirmMock.mockImplementation(() => new Promise<string>((resolve) => { finishConfirm = resolve }))
    const wrapper = mount(EConfigCenterPage, { props, attachTo: document.body })
    try {
      await flushPromises()
      await wrapper.find('[data-testid="config-group-card"]').trigger('click')
      await flushPromises()
      expect(document.body.textContent).toContain('恢复默认')
      await wrapper.findComponent(EInput).get('input').setValue('0.3.0')
      const save = Array.from(document.querySelectorAll<HTMLButtonElement>('[data-slot="dialog-footer"] button'))
        .find((button) => button.textContent?.trim() === '保存')!
      expect(save.form).toBe(wrapper.findComponent(EForm).get('form').element)
      expect(save.type).toBe('submit')
      save.click()
      save.click()
      await vi.waitFor(() => expect(confirmMock).toHaveBeenCalledOnce())
      expect(updateConfigGroup).not.toHaveBeenCalled()
    } finally {
      finishConfirm?.('cancel')
      await flushPromises()
      wrapper.unmount()
    }
  })

  it('点问号展示作用场景影响且不打开编辑弹层', async () => {
    const wrapper = mount(EConfigCenterPage, { props, attachTo: document.body })
    await flushPromises()
    vi.mocked(fetchConfigGroup).mockClear()
    await wrapper.find('[data-testid="config-group-help"]').trigger('click')
    await flushPromises()
    expect(fetchConfigGroup).not.toHaveBeenCalled()
    const html = document.body.innerHTML
    expect(html).toContain('作用')
    expect(html).toContain('卡住过旧 SDK')
    expect(html).toContain('场景')
    expect(html).toContain('影响')
    wrapper.unmount()
  })

  it('小数单价步进 0.01，避免最小值 0.01 把 0.8 吸成 1.01', async () => {
    vi.mocked(fetchConfigGroup).mockResolvedValue({
      data: {
        group_key: 'export.cost',
        group_title: '流量单价',
        group_description: '出站流量产品价',
        items: [
          {
            group_key: 'export.cost',
            field_key: 'yuan_per_gib',
            label: '元/GiB',
            help: '列表费用按此折算',
            value_type: 'float',
            value: 0.8,
            default_value: 0.8,
            min_value: 0.01,
            max_value: 100,
            max_length: null,
            enum_options: null,
            unit: '元/GiB',
            required: true,
            sort_order: 0,
            updated_at: '',
          },
        ],
      },
    } as never)
    const wrapper = mount(EConfigCenterPage, { props, attachTo: document.body })
    await flushPromises()
    await wrapper.find('[data-testid="config-group-card"]').trigger('click')
    await flushPromises()
    const field = wrapper.findComponent({ name: 'ENumberField' })
    expect(field.exists()).toBe(true)
    expect(field.props('step')).toBe(0.01)
    expect(field.props('min')).toBe(0.01)
    wrapper.unmount()
  })

  it('体积字段即使 unit 空也显示 500 MB 而不是原始字节', async () => {
    vi.mocked(fetchConfigGroup).mockResolvedValue({
      data: {
        group_key: 'export.limits',
        group_title: '流式查询上限',
        group_description: '文件导出单次上限',
        items: [
          {
            group_key: 'export.limits',
            field_key: 'max_estimated_bytes',
            label: '最大预估字节',
            help: '单次预估字节上限(压缩后),超出 422',
            value_type: 'int',
            value: 524288000,
            default_value: 524288000,
            min_value: 1,
            max_value: 2147483648,
            max_length: null,
            enum_options: null,
            unit: '',
            required: true,
            sort_order: 1,
            updated_at: '',
          },
        ],
      },
    } as never)
    const wrapper = mount(EConfigCenterPage, { props, attachTo: document.body })
    await flushPromises()
    await wrapper.find('[data-testid="config-group-card"]').trigger('click')
    await flushPromises()
    const html = document.body.innerHTML
    expect(html).not.toContain('524,288,000')
    expect(html).not.toContain('524288000')
    expect(html).toContain('500')
    expect(html).toContain('MB')
    wrapper.unmount()
  })
})
