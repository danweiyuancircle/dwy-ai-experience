import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { aiExamples } from '../playground/catalog'
import * as components from '../src/ai'

it('AI 子入口与独立预览一一对应，页面实际挂载目标组件', async () => {
  expect(aiExamples.map(item => item.names).sort()).toEqual(Object.keys(components).sort())
  for (const { load, names } of aiExamples) {
    const { default: Demo } = await load()
    const wrapper = mount(Demo, { props: { name: names } })
    expect(wrapper.findComponent(components[names as keyof typeof components]).exists(), names).toBe(true)
    wrapper.unmount()
  }
})
