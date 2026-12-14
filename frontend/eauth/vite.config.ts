import { fileURLToPath } from 'node:url'
import vue from '@vitejs/plugin-vue'
import dts from 'vite-plugin-dts'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [vue(), dts({ tsconfigPath: './tsconfig.json', cleanVueFileName: true })],
  build: {
    lib: { entry: {
      index: fileURLToPath(new URL('./src/index.ts', import.meta.url)),
      'account/index': fileURLToPath(new URL('./src/account/index.ts', import.meta.url)),
      'api-key/index': fileURLToPath(new URL('./src/api-key/index.ts', import.meta.url)),
    }, formats: ['es'], fileName: (_, name) => name + '.js' },
    rollupOptions: { external: ['vue', 'vue-router', '@dwydev/ekit', '@dwydev/eadmin/components', '@dwydev/eui', 'lucide-vue-next'] },
  },
})
