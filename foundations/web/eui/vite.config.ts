import { resolve } from 'node:path'
import vue from '@vitejs/plugin-vue'
import dts from 'vite-plugin-dts'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [
    vue(),
    dts({
      tsconfigPath: './tsconfig.json',
      outDir: 'dist',
      cleanVueFileName: true,
    }),
  ],
  resolve: {
    alias: {
      '@': resolve(__dirname, 'src'),
    },
  },
  build: {
    lib: {
      entry: {
        'blue/admin/index': resolve(__dirname, 'src/blue/admin/index.ts'),
        'blue/auth/index': resolve(__dirname, 'src/blue/auth/index.ts'),
        'blue/management/index': resolve(__dirname, 'src/blue/management/index.ts'),
        'blue/payment/index': resolve(__dirname, 'src/blue/payment/index.ts'),
        'blue/shell/index': resolve(__dirname, 'src/blue/shell/index.ts'),
        'blue/index': resolve(__dirname, 'src/blue/index.ts'),
        'kit/index': resolve(__dirname, 'src/kit/index.ts'),
        'admin/index': resolve(__dirname, 'src/admin/index.ts'),
        'admin/config/index': resolve(__dirname, 'src/admin/config/index.ts'),
        'admin/announcements/index': resolve(__dirname, 'src/admin/announcements/index.ts'),
        'admin/components/index': resolve(__dirname, 'src/admin/components/index.ts'),
        'admin/composables/index': resolve(__dirname, 'src/admin/composables/index.ts'),
        'utils/status-tone': resolve(__dirname, 'src/utils/status-tone.ts'),
        'auth/index': resolve(__dirname, 'src/auth/index.ts'),
        'auth/account/index': resolve(__dirname, 'src/auth/account/index.ts'),
        'auth/api-key/index': resolve(__dirname, 'src/auth/api-key/index.ts'),
        'payment/index': resolve(__dirname, 'src/payment/index.ts'),
        index: resolve(__dirname, 'src/index.ts'),
        'charts/index': resolve(__dirname, 'src/charts/index.ts'),
        'motion/index': resolve(__dirname, 'src/motion/index.ts'),
      },
      formats: ['es'],
      fileName: (_, entryName) => entryName + '.js',
    },
    rollupOptions: {
      external: [
        'vue', 'vue-router', 'axios', /^dayjs(?:\/|$)/, 'file-saver', 'js-cookie', 'qs', 'qrcode.vue',
        'reka-ui',
        '@tanstack/vue-table',
        '@tanstack/vue-virtual',
        /^@unovis\/vue(?:\/|$)/,
        '@vueuse/core',
        'class-variance-authority',
        'clsx',
        'embla-carousel',
        'embla-carousel-vue',
        'lucide-vue-next',
        'motion-v',
        'tailwind-merge',
        'vee-validate',
        '@vee-validate/zod',
        'vue-sonner',
        'zod',
        '@internationalized/date',
      ],
      output: {
        // 由 bundler 的模板清理 SFC 虚拟模块名，避免产物路径包含查询串。
        entryFileNames: '[name].js',
        preserveModules: true,
        preserveModulesRoot: 'src',
      },
    },
    cssCodeSplit: true,
  },
})
