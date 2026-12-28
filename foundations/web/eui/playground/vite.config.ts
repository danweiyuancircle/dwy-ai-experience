import { fileURLToPath } from 'node:url'
import { defineConfig, mergeConfig } from 'vite'
import shared from '../cloud/vite.config'
import { publicApi } from './public-api.mjs'

export default mergeConfig(shared, defineConfig({
  plugins: [{
    name: 'eui-public-api',
    resolveId(id) { if (id === 'virtual:eui-public-api') return '\0' + id },
    load(id) {
      if (id !== '\0virtual:eui-public-api') return
      this.addWatchFile(fileURLToPath(new URL('../package.json', import.meta.url)))
      return 'export default ' + JSON.stringify(publicApi())
    },
  }],
  // 多个示例复用的小模块会产生大量首屏请求。仅合并共享依赖，示例和源码继续按需加载。
  build: {
    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            { name: 'runtime', test: /node_modules\/(vue|@vue|vue-router)\//, priority: 3 },
            { name: 'primitives', test: /node_modules\/(reka-ui|@floating-ui)\//, minShareCount: 2, priority: 2 },
            { name: 'shared', test: /\/(src|node_modules)\//, minShareCount: 3 },
          ],
        },
      },
    },
  },
}))
