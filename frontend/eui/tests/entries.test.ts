import { expect, it } from 'vitest'
import metadata from '../package.json'
import * as ui from '../src'

it('业务入口独立，根入口不注册业务模块', () => {
  for (const name of ['kit', 'admin', 'auth', 'payment']) {
    expect(metadata.exports).toHaveProperty(['./' + name])
  }
  for (const name of ['EAdminShell', 'EAdminLogin', 'createRequest', 'EPaymentDialog']) {
    expect(ui).not.toHaveProperty(name)
  }
})
