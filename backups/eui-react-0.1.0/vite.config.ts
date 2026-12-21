import { resolve } from 'node:path'
import { dependencies, peerDependencies } from './package.json'
import { defineConfig } from 'vite'
import tailwindcss from '@tailwindcss/vite'

const external = new Set([...Object.keys(dependencies), ...Object.keys(peerDependencies)])

export default defineConfig({
  resolve: { alias: { '@': resolve('src') } },
  plugins: [tailwindcss()],
  build: {
    cssCodeSplit: true,
    lib: {
      entry: Object.fromEntries(['index', 'icons', 'core', 'auth', 'payment', 'motion', 'admin', 'charts', 'theme'].map(name =>
        [name, 'src/' + name + (name === 'theme' ? '.css' : name === 'icons' || name === 'core' || name === 'index' ? '.ts' : '.tsx')])),
      formats: ['es'],
      fileName: (_, name) => name + '.js',
      cssFileName: 'theme',
    },
    rolldownOptions: {
      external: id => external.has(id.split('/').slice(0, id.startsWith('@') ? 2 : 1).join('/')),
      output: {
        preserveModules: true,
        preserveModulesRoot: resolve('src'),
        entryFileNames: '[name].js',
      },
    },
  },
})
