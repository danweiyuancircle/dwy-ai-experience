import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import EThemePreview from '../playground/EThemePreview.vue'

it('配色直接引用主题变量，排版和间距分别展示实际样式', async () => {
  const view = mount(EThemePreview, { props: { section: 'theme' } })
  for (const token of ['primary', 'primary-foreground', 'background', 'border', 'ring', 'destructive']) {
    expect(view.html()).toContain('var(--' + token + ')')
  }
  expect(view.get('a[href="#/play/components/EButton"]').text()).toBe('按钮')
  expect(view.get('input').attributes('aria-label')).toBe('输入框预览')
  await view.get('button').trigger('click')
  expect(view.findComponent({ name: 'EDialog' }).props('open')).toBe(true)
  await view.setProps({ section: 'typography' })
  expect(view.get('.text-2xl').text()).toBe('页面标题')
  expect(view.find('.font-mono').exists()).toBe(true)
  expect(view.text()).not.toContain('语义色')
  await view.setProps({ section: 'spacing' })
  expect(view.text()).toContain('间距')
  expect(view.text()).toContain('圆角')
  for (const size of ['sm', 'md', 'lg', 'xl']) expect(view.find('.rounded-' + size).exists()).toBe(true)
})
