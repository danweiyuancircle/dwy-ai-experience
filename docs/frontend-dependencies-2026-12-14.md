# 前端基础库依赖检查 · 2026-12-14

范围覆盖 foundations/web/eui、foundations/web/eadmin、foundations/web/eauth、foundations/web/ekit 和 foundations/web/playground。下表记录升级前的 pnpm-lock.yaml 和当时的 registry 查询。告警按依赖路径归属，数量不等于实际可利用漏洞数。

后续已升级 Axios 1.22.0、js-cookie 3.0.8、qs 6.17.2、Vue 3.5.47。四个库的 Vue peer 和 EKit 的 Axios peer 同步提高下限。生产审计复查仍有 Playground 的 markdown-it、linkify-it、Zod 以及 CLI 的 Handlebars 告警。

## 优先处理

| 路径 | 本地解析 | 建议验证版本 | 验证重点 |
|---|---|---|---|
| EKit → axios | 1.14.0 | 1.22.0 | 请求拦截、刷新、取消、上传，核查 form-data 和 follow-redirects。axios 为 peer，消费方也要检查实际锁定版本 |
| EKit → js-cookie、qs | 3.0.5、6.15.0 | 3.0.8、6.17.2 | Cookie 读写删除、嵌套查询参数和数组编码 |
| Playground → markdown-it | 14.1.1 | 14.3.3 | 保留 14.x，检查 linkify-it 及外链渲染 |
| Vue 及其编译器、服务端渲染器 | 3.5.32 | 3.5.47 | 统一工作区版本，复查 postcss、nanoid、source-map-js 和 SSR |
| Playground → Zod | 3.25.76 | 单独评估 4.6.7 | 审计修复线为 4.6.6。EUI、EKit 声明 3.x，联动检查 @vee-validate/zod、表单错误映射与消费者类型 |

工作区审计还发现两条严重告警，均来自 dwy-cli → handlebars 4.7.9，建议独立升级至至少 4.7.10 后回归模板生成与同步。见 [GHSA-8r5x-fm3f-whwj](https://github.com/advisories/GHSA-8r5x-fm3f-whwj) 和 [GHSA-p8wg-vrv2-v86f](https://github.com/advisories/GHSA-p8wg-vrv2-v86f)。

## UI 依赖

EUI 已使用 [Reka UI](https://reka-ui.com/docs/guides/migration)，锁文件中没有 radix-vue。foundations/web/eui/package.json 升级前声明 reka-ui ^2.10.4 和 Vue ^3.5.0。已有锁文件使用 2.10.4，新安装可能解析到 2.12.0。

- 维持 Vue 3.5.0 下限时，先验证 Reka UI 2.11.0（Vue ≥3.4.0），发布依赖范围需排除 2.12。只更新本仓库锁文件不能约束下游解析。
- 接受 Vue ≥3.5.22 时，建议统一消费方基线后验证 2.12.0。重点复测选择器、键盘焦点、弹层、日期、步骤条和 SSR。最低版本变动需写入迁移说明。
- 可随常规回归验证 @internationalized/date 3.12.0 → 3.12.4、@tanstack/vue-virtual 3.13.23 → 3.13.60、tailwind-merge 3.5.0 → 3.7.3。
- TanStack Table 8 → 9、VueUse 14 → 15、Vue Router 4 → 5 分开做 API 迁移评估，避免将表格、组合函数和路由的行为变化混入本次新增组件。

## 复核

在仓库根目录使用 pnpm 10.19.0。升级后重新运行生产审计、各包测试和构建，并验证安装包消费路径。

```sh
pnpm --filter './foundations/web/*' outdated --format json
pnpm view reka-ui@2.11.0 peerDependencies
pnpm view reka-ui@2.12.0 peerDependencies
pnpm audit --prod --registry=https://registry.npmjs.org/
pnpm -C foundations/web/eadmin smoke:pack
```
