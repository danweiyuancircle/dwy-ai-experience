import { createApp } from 'vue'
import { createMemoryHistory, createRouter } from 'vue-router'
import 'vue-sonner/style.css'
import './style.css'
import EPlayground from './EPlayground.vue'

// 认证示例的登录、注册跳转仅在内存中生效，不覆盖门户和 Cloud 的地址。
const router = createRouter({
  history: createMemoryHistory(),
  routes: [{ path: '/:pathMatch(.*)*', component: EPlayground }],
})
createApp(EPlayground).use(router).mount('#app')
