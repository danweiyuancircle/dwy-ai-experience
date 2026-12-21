import { resolve } from 'node:path'
import tailwindcss from '@tailwindcss/vite'
import vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [vue(), tailwindcss()],
  resolve: {
    alias: {
      '@dwydev/eui/theme': resolve(__dirname, '../eui/src/theme/index.css'),
      '@dwydev/eui/charts': resolve(__dirname, '../eui/src/charts/index.ts'),
      '@dwydev/eui/motion': resolve(__dirname, '../eui/src/motion/index.ts'),
      '@dwydev/eui/kit': resolve(__dirname, '../eui/src/kit/index.ts'),
      '@dwydev/eui/auth': resolve(__dirname, '../eui/src/auth/index.ts'),
      // 开发期直连源码，免先 build admin
      '@dwydev/eui/admin/components': resolve(__dirname, '../eui/src/admin/components/index.ts'),
      '@dwydev/eui/admin/composables': resolve(__dirname, '../eui/src/admin/composables/index.ts'),
      '@dwydev/eui/admin': resolve(__dirname, '../eui/src/admin/index.ts'),
      '@dwydev/eui': resolve(__dirname, '../eui/src/index.ts'),
      '@': resolve(__dirname, '../eui/src'),
    },
    // 避免 admin 与 playground 各解析一份 vue-router 导致 inject 丢失
    dedupe: ['vue', 'vue-router'],
  },
  assetsInclude: ['**/*.md'],
  server: {
    port: 7188,
  },
})
