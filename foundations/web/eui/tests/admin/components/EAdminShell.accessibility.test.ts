/** 折叠后 logo 图标仍有完整首页链接名称。 */
import { defineComponent } from 'vue'
import { mount } from '@vue/test-utils'
import { describe, expect, it, vi } from 'vitest'
import { createMemoryHistory, createRouter } from 'vue-router'
import EAdminShell from '../../../src/admin/components/EAdminShell.vue'

vi.mock('@/kit', async () => {
  const { ref } = await import('vue')
  return { useStorage: () => ref(true) }
})

describe('EAdminShell 无障碍', () => {
  it('宿主提供页头时替换自动页头，保留操作和路由正文', async () => {
    const router = createRouter({ history: createMemoryHistory(), routes: [
      { path: '/', meta: { title: '账单' }, component: { template: '<p>明细表</p>' } },
    ] })
    await router.push('/')
    const wrapper = mount(EAdminShell, {
      props: { title: '测试管理台', menuItems: [] },
      global: { plugins: [router], stubs: { EAdminLayout: { template: '<div><slot /></div>' } } },
      slots: { pageHeader: '<h1>账单</h1>', actions: '<button>查询</button>' },
    })
    expect(wrapper.text()).toBe('账单查询明细表')
    expect(wrapper.find('[data-slot="admin-page-hero"]').exists()).toBe(false)
    wrapper.unmount()
  })
  it('滚动视口给贴边控件的焦点环留出空间且不改变内容对齐', async () => {
    const router = createRouter({ history: createMemoryHistory(), routes: [
      { path: '/', component: { template: '<input />' } },
      { path: '/settings', meta: { pageWidth: 'narrow' }, component: { template: '<input />' } },
    ] })
    await router.push('/')
    const wrapper = mount(EAdminShell, {
      props: { title: '测试管理台', menuItems: [] },
      global: { plugins: [router], stubs: { EAdminLayout: { template: '<div><slot /></div>' }, EAdminPageHero: true } },
    })
    const viewport = wrapper.get('input').element.parentElement!
    expect([...viewport.classList]).toEqual(expect.arrayContaining(['overflow-y-auto', 'p-1', '-m-1']))
    const page = viewport.parentElement!
    expect(page.classList.contains('max-w-[50rem]')).toBe(false)
    await router.push('/settings')
    expect(page.contains(wrapper.get('input').element)).toBe(true)
    expect(page.contains(wrapper.get('e-admin-page-hero-stub').element)).toBe(true)
    expect([...page.classList]).toEqual(expect.arrayContaining(['mx-auto', 'max-w-[50rem]']))
    wrapper.unmount()
  })

  it('侧栏折叠时仍可读出系统名称和首页用途', async () => {
    const router = createRouter({ history: createMemoryHistory(), routes: [{ path: '/', component: { template: '<div />' } }] })
    await router.push('/')
    const wrapper = mount(EAdminShell, {
      props: { title: '测试管理台', logo: '/logo.svg', menuItems: [], collapsedStorageKey: 'audit:collapsed' },
      global: {
        plugins: [router],
        stubs: {
          EAdminLayout: defineComponent({ template: '<div><slot name="logo" /><slot /></div>' }),
          EAdminPageHero: true,
        },
      },
    })
    expect(wrapper.get('a').attributes('aria-label')).toBe('测试管理台首页')
    wrapper.unmount()
  })

  it.each(['/', ''])('未配置 logo 的折叠品牌区仍显示图标，logoTo=%s', async (logoTo) => {
    const router = createRouter({ history: createMemoryHistory(), routes: [{ path: '/', component: { template: '<div />' } }] })
    await router.push('/')
    const wrapper = mount(EAdminShell, {
      props: { title: '测试管理台', logoTo, menuItems: [] },
      global: {
        plugins: [router],
        stubs: {
          EAdminLayout: defineComponent({ template: '<div><slot name="logo" /><slot /></div>' }),
          EAdminPageHero: true,
        },
      },
    })
    expect(wrapper.find('svg').exists()).toBe(true)
    expect(wrapper.get('svg').attributes('aria-hidden')).toBe('true')
    expect(wrapper.get('svg').classes()).toContain('h-7')
    if (logoTo) expect(wrapper.get('a').attributes('aria-label')).toBe('测试管理台首页')
    else expect(wrapper.find('a').exists()).toBe(false)
    wrapper.unmount()
  })
})
