import { expect, it } from 'vitest'
import metadata from '../package.json'
import * as ui from '../src'

it('根入口使用 blue 实现，blue 不再作为别名入口', () => {
  for (const name of ['kit', 'admin', 'auth', 'payment']) {
    expect(metadata.exports).toHaveProperty(['./' + name])
  }
  expect(metadata.exports).not.toHaveProperty('./blue')
  expect(metadata.exports).not.toHaveProperty('./blue/theme')
  expect(ui).toHaveProperty('EDataTable')
  expect(ui).toHaveProperty('EPanel')
})
