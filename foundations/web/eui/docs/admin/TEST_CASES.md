# @dwydev/eui/admin 测试用例

`foundations/web/eui/tests/admin/components/business.test.ts` 覆盖筛选草稿、批量选择、分页选择透传、列设置和固定、变更记录、空间及导入校验。

| 用例 | 文件 | 说明 |
|------|------|------|
| 相对 path 归一化为绝对 path | `tests/create-admin-shell.test.ts` | `quota` → `/quota` |
| 已是绝对 path 不重复前缀 | 同上 | `/keys` 保持 |
| 根 path 保持为 `/` | 同上 | `''` 与 `/` |
| 按 order 合并菜单并注入默认 meta | 同上 | 菜单顺序、children、requiresAuth/layout |
| showInMenu=false 只注册路由 | 同上 | 菜单无该项、routes 仍有 |
| 窄屏顶栏中间空槽不接收指针 | `tests/components/EAdminShell.test.ts` | 读源码断言 `data-slot` 与 `pointer-events`;空槽不挡汉堡，右侧用户菜单仍可点 |

壳布局：`#header-center` 吃剩余宽度、`#header-extra` 靠右。中间槽默认不接收指针（空槽不挡汉堡），可点内容由插槽自己打开 `pointer-events-auto`。
