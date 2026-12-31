# @dwydev/eui 测试用例清单

- `foundations/web/eui/tests/kit/copy/copy.test.ts`、`foundations/web/eui/tests/blue-auth.test.ts` 和 `foundations/web/eui/tests/components/business.test.ts` 验证没有 Clipboard API 时 copyText、EAdminAiKeyCard 和 ECodeBlock 仍可复制，浏览器拒绝时按失败处理。浏览器用非本机 HTTP 地址打开 `#/play/auth` 的密钥页，分别复制 AI Key 和弹窗内的 Secret Key，粘贴内容应一致。

- `foundations/web/eui/tests/blue.test.ts` 检查 EDialog 和 ESheet 关闭按钮使用 focus-visible。纯展示弹窗与抽屉用鼠标或触屏打开时无焦点环，键盘操作保留焦点环。

- 在 `foundations/web/eui` 运行 `node --test playground/*.test.mjs playground/*/*.test.mjs`。对照 package.json 检查入口、导出类型、同名组件关联和示例源码。分组测试核对工具、图表与动效、扩展组件清单。
- 浏览器检查桌面亮色与手机暗色。搜索 maskPhone 后进入 API 索引并复制导入语句，查看工具与模板源码。独立预览后台模板，切换后台示例菜单并检查登录预览禁用输入和提交。
- `foundations/web/eui/playground/catalog.test.mjs` 检查六类页面模板的名称、独立地址、搜索结果和按需加载入口。
- 浏览器验收时搜索「页面模板」，分别检查标准列表查询翻页、统计明细筛选与汇总联动、网格和列表切换保留查询、数据概览周期联动、对象详情返回、设置表单校验与取消。核对顶栏标题只出现一次、窄屏筛选换行、分页不随表身滚动。原有 EAdminShell 无顶栏标题时核对正文页头仍可见。

- `foundations/web/eui/tests/blue-card.test.ts` 覆盖网格卡片的主题圆角、头部、内容、操作和网格列表单选。原有快捷标题与显式组合保持可用。
- `foundations/web/eui/tests/components/tooltip.test.ts` 覆盖普通提示的默认插槽、关闭状态、方向、禁用、延迟与点击触发。
- `foundations/web/eui/tests/components/tooltip-overflow.test.ts` 覆盖链接截断提示与点击透传、单行宽度与两行高度测量、占位符、触发文字和浮层样式分离、键盘与触屏打开、点按固定、移入浮层、Esc 与外部关闭、内容变化和父行点击隔离。
- `foundations/web/eui/tests/admin/components/record-search/` 验证查询按钮在窄屏保留辅助名称。
- `foundations/web/eui/tests/blue-admin.test.ts` 和 `foundations/web/eui/tests/blue.test.ts` 检查布局高度传递和窄屏分页。浏览器回归需验证长页可达、表格单独滚动及分页留在可视区。

5.0 回归覆盖配置日期选择与清空、记录标题、搜索清空事件和窄屏键盘提示。安装包用例检查默认 Blue 主题、首屏 JS/CSS、账号、管理和 shell 入口。

轮播测试使用 Vue ref 绑定视口；配置测试在 EConfigProvider 默认插槽中挂载消费组件，验证默认尺寸和层级。

> 本轮 Vitest 基准为 154 个文件、1299 个用例。Node 26 下如原生 Web Storage 遮蔽 jsdom，使用 NODE_OPTIONS=--no-experimental-webstorage。

- `foundations/web/eui/tests/blue-playground.test.ts` 验证菜单和三种切换组件的八种示例渲染，对照 Blue 根入口检查组件及消息函数目录、形态数量和去重，同时验证管理深链接、父级展开、选中项与详情面包屑。浏览器验收在 320、390、768 px 逐项打开概览和详情，确认没有整页横向溢出，检查触屏搜索、形态切换、重置、抽屉和翻页。
- `foundations/web/eui/tests/blue.test.ts`、`foundations/web/eui/tests/blue-admin.test.ts` 检查语言切换、窄屏弹窗与分页、分行模式全选和排序。认证、支付和管理测试分别验证中英文配置与宿主文案。配置中心验证最小 300 秒时可输入 2 小时并传回 7200 秒，保留原生上下限校验。
- `foundations/web/eui/playground/catalog.test.mjs` 验证第二版目录链接唯一、系统路径及组件名搜索。Cloud 测试检查父子菜单的分组及路径，流量包覆盖价格、优惠日期、查询与保存校验。在 `foundations/web/eui` 执行 `node --test playground/catalog.test.mjs cloud/*/*.test.mjs`。
- `foundations/web/eui/tests/blue.test.ts` 验证一级和二级当前菜单使用侧栏强调色，详情路径自动展开所属分组。
- `foundations/web/eui/tests/blue-admin.test.ts` 验证速览零值、操作插槽、关闭通知及服务端排序回显。`foundations/web/eui/tests/blue-auth.test.ts` 核对注册协议勾选框的可见标签和关联关系。

- `foundations/web/eui/tests/blue-business.test.ts` 验证确认弹窗取消及卸载、行操作键盘选择、空菜单和加载禁用。
- `foundations/web/eui/tests/blue-forms.test.ts` 验证异步建议、日期、数值、开关及选择器。
- `foundations/web/eui/tests/blue-auth.test.ts` 验证策略、登录、设密、凭证及邮箱冷却。
- `foundations/web/eui/tests/blue-admin.test.ts` 验证四列指标、图表卡说明与筛选、跨页选择、排序、行操作、输入法、状态语义、长文本省略、分页与表身分离、翻页回顶和当前页主题色。
- `foundations/web/eui/tests/blue-management.test.ts` 验证单位换算和公告、配置加载边界，以及普通和高级配置同表搜索。
- `foundations/web/eui/tests/admin/composables/useLocalList.test.ts` 验证全量列表筛选、切页和数据缩减后的页码修正。
- `foundations/web/eui/tests/blue-payment.test.ts` 验证付款码、过期时间及关闭与取消分离。
- `foundations/web/eui/tests/blue.test.ts` 同时覆盖按钮加载禁用与事件、链接禁用和表格搜索翻页。
- `foundations/web/eui/tests/fixtures/bundle.mjs` 用安装后的 Blue 按钮入口检查按需加载、侧栏样式和预设，防止混入原布局。
- `foundations/web/eui/cloud` 的五个 Node 用例覆盖公开路由、控制台菜单、后台列表、详情入口和日活日期。
- `foundations/web/eui/tests/sync-ui.test.mjs` 检查独立主题使用官方变量，并拒绝执行远程表达式。

`foundations/web/eui/tests/components/expandable-text.test.ts` 覆盖两行刚好放下、行尾操作留位、展开与收起、替换原文、单行和组合字符截断。

`foundations/web/eui/tests/components/business.test.ts` 覆盖源码转义与行标记、动态追加执行步骤、附件移除事件、问卷保留答案及目录与文件单选。
>
> 运行命令：`cd foundations/web/eui && pnpm vitest run`

---

## 图表与动效

| 测试文件 | 用例 |
| --- | --- |
| `foundations/web/eui/tests/components/charts.test.ts` | 折线明细区分缺失点和零值并使用格式化函数。柱图先显示加载态，再显示空态或有效零值。环图零总量显示空态，正值显示数值和占比。折线系列重排保留颜色。 |
| `foundations/web/eui/tests/components/motion.test.ts` | 基础转场使用指定预设并保留 Vue 条件渲染。开启减少动态效果时，重排复用列表节点并保留焦点。 |

## 1. cn 工具函数（7 个）

`src/utils/cn.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 合并 class 字符串 | `cn('foo', 'bar')` → `'foo bar'` |
| 2 | 条件 class（clsx 语法） | `false && 'hidden'` 被过滤，`true && 'visible'` 保留 |
| 3 | 数组输入 | `cn(['a', 'b'], 'c')` → `'a b c'` |
| 4 | 对象输入 | `{ 'text-red': true, 'text-blue': false }` → 只保留 true 的 key |
| 5 | Tailwind 冲突合并 | `cn('px-2', 'px-4')` → `'px-4'`，后者优先 |
| 6 | undefined/null 输入 | 自动忽略，只保留有效值 |
| 7 | 无参数调用 | 返回空字符串 |

---

## 2. EAlert 组件（14 个）

`src/components/alert/EAlert.test.ts`

### 渲染

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染 role="alert" | 根元素具有 `role="alert"` 无障碍属性 |
| 2 | 渲染 title prop | 通过 `title` prop 传入标题文本，`[data-slot="alert-title"]` 显示对应内容 |
| 3 | 渲染 description prop | 通过 `description` prop 传入描述文本 |
| 4 | 默认插槽作为描述 | 默认 slot 内容渲染到 `[data-slot="alert-description"]` |
| 5 | title 插槽 | 通过 title slot 自定义标题内容 |
| 6 | 无标题时隐藏标题区域 | 未传 title prop 和 slot 时，`[data-slot="alert-title"]` 不渲染 |
| 7 | 无描述时隐藏描述区域 | 未传 description 和默认 slot 时，`[data-slot="alert-description"]` 不渲染 |
| 8 | data-slot 属性 | 根元素具有 `data-slot="alert"` |

### 变体

| # | 用例 | 测试要点 |
|---|------|---------|
| 9 | 默认变体样式 | 默认 variant 包含 `bg-card` class |
| 10 | destructive 变体样式 | `variant="destructive"` 包含 `text-destructive` class |

### 关闭按钮

| # | 用例 | 测试要点 |
|---|------|---------|
| 11 | 默认隐藏关闭按钮 | 未设置 `closable` 时无 button 元素 |
| 12 | closable 显示关闭按钮 | `closable=true` 时渲染 button，含 `aria-label="Close alert"` |
| 13 | 点击关闭触发 close 事件 | 点击关闭按钮后 emit `close` 事件 |

### 自定义

| # | 用例 | 测试要点 |
|---|------|---------|
| 14 | 合并自定义 class | 传入 `class="my-alert"` 后 class 列表包含 `my-alert` |

---

## 3. EBadge 组件（7 个）

`src/components/badge/EBadge.test.ts`

### 渲染

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染插槽内容 | 默认 slot 文本正确显示 |
| 2 | 默认渲染为 div | 根元素标签为 `DIV`（Primitive 默认行为） |
| 3 | data-slot 属性 | 根元素具有 `data-slot="badge"` |

### 变体

| # | 用例 | 测试要点 |
|---|------|---------|
| 4 | 默认变体样式 | 默认 variant 包含 `bg-primary` class |
| 5 | secondary 变体样式 | `variant="secondary"` 包含 `bg-secondary` class |
| 6 | destructive 变体样式 | `variant="destructive"` 包含 `bg-destructive` class |
| 7 | outline 变体样式 | `variant="outline"` 包含 `text-foreground` class |

### 自定义

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | 合并自定义 class | 传入 `class="my-class"` 后 class 列表包含 `my-class` |

---

## 4. EButton 组件（13 个）

`foundations/web/eui/tests/components/button.test.ts`

全局尺寸从 sm 切换至 lg 时默认按钮响应更新，显式 icon 尺寸保持方形。

### 渲染

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 默认渲染 button 元素 | 存在 `<button>`，slot 文本正确显示 |
| 2 | data-slot 隐含 | 通过 `find('button')` 定位 |

### 变体

| # | 用例 | 测试要点 |
|---|------|---------|
| 3 | 默认变体样式 | 默认 variant 包含 `bg-primary` class |
| 4 | destructive 变体样式 | `variant="destructive"` 包含 `bg-destructive` class |
| 5 | outline 变体样式 | `variant="outline"` 包含 `border` + `bg-background` class |

### 尺寸

| # | 用例 | 测试要点 |
|---|------|---------|
| 6 | sm 尺寸 | `size="sm"` 包含 `h-8` class |
| 7 | lg 尺寸 | `size="lg"` 包含 `h-10` class |

### 状态

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | disabled 禁用 | `disabled=true` 时具有 `disabled` 属性 |
| 9 | loading 加载中 | `loading=true` 时显示 SVG spinner 且自动 disabled |
| 10 | loading=false 无 spinner | `loading=false` 时不渲染 SVG |

### 交互

| # | 用例 | 测试要点 |
|---|------|---------|
| 11 | 点击事件 | 正常状态可点击，无 disabled 属性 |
| 12 | disabled 时不可点击 | disabled 状态点击后仍保持 disabled 属性 |

### 自定义

| # | 用例 | 测试要点 |
|---|------|---------|
| 13 | 合并自定义 class | 传入自定义 class 后同时保留变体 class（如 `bg-primary`） |

---

## 5. EInput 组件（49 个）

`tests/components/input.test.ts`

### 原生属性与键盘操作回归（7 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 原生属性和事件正确透传 | id、aria-label、aria-labelledby、aria-describedby、inputmode、required 作用于 input；class/style 保留根容器；Enter 只触发一次；属性更新同步生效 |
| 2 | 键盘清空与焦点恢复 | 清空按钮有名称、可 Tab 到达；清空后移除按钮并回焦 input；clear 只派发一次 |
| 3 | 密码可见性语义 | 按钮可 Tab 到达，名称与 aria-pressed 随状态更新；禁用后不可切换 |
| 4 | 操作文案国际化 | 清空、显示密码、隐藏密码使用 Provider locale，支持运行期局部覆盖 |
| 5 | 普通输入纠错属性透传 | spellcheck=false/true/空串、autocorrect=on/off/空串保留原生含义；tabindex=0 不被当成缺省值 |
| 6–7 | 密码输入纠错保护 | type=password 和 showPassword 模式均强制 spellcheck=false、autocorrect=off；显示明文仍保护，退出密码模式后恢复调用方属性 |

### 原生类型与选区回归（16 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1–9 | email / number / date / month / week / time / datetime-local / range / color 输入 | 保留原生 type 和输入值；排空异步光标恢复后无 InvalidStateError |
| 10 | email 原生校验 | 无效邮箱保留 typeMismatch，不降级为 text |
| 11–15 | text / search / tel / url / password 选区恢复 | 父层规范化值后仍保留选择起止位置 |
| 16 | 输入期间切换 type | 父层改为 email 后按恢复时能力跳过选区 |

共享 `src/composables/useSecureValue.ts` 同时补充 textarea 选区回归：
`tests/components/textarea.test.ts` 中验证父层规范化值后仍保留选区。

### 渲染

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染 input 元素 | 组件内存在 `<input>` |
| 2 | placeholder 属性 | `placeholder` prop 传递到 input 元素 |
| 3 | 默认 type 为 text | 未指定时 `type="text"` |
| 4 | maxlength 属性 | `maxlength` prop 传递到 input 元素 |
| 5 | data-slot 属性 | 根容器具有 `data-slot="input-root"` |

### 状态

| # | 用例 | 测试要点 |
|---|------|---------|
| 6 | disabled 禁用 | `disabled=true` 时 input 具有 disabled 属性 |
| 7 | readonly 只读 | `readonly=true` 时 input 具有 readonly 属性 |

### 尺寸

| # | 用例 | 测试要点 |
|---|------|---------|
| 8 | sm 尺寸 | `size="sm"` 时 input 包含 `h-8` class |
| 9 | lg 尺寸 | `size="lg"` 时 input 包含 `h-10` class |

### 事件

| # | 用例 | 测试要点 |
|---|------|---------|
| 10 | input 事件（v-model） | 输入文本后 emit `update:modelValue` 携带输入值 |
| 11 | blur 事件 | 失焦后 emit `blur` |
| 12 | focus 事件 | 聚焦后 emit `focus` |

### 清除功能

| # | 用例 | 测试要点 |
|---|------|---------|
| 13 | clearable 有值时显示清除按钮 | `clearable=true` + 有值时渲染 button |
| 14 | clearable 空值时隐藏清除按钮 | `clearable=true` + 空值时无 button |
| 15 | 点击清除 | 点击清除按钮后 emit `update:modelValue` 为空串 + emit `clear` |

### 密码切换

| # | 用例 | 测试要点 |
|---|------|---------|
| 16 | showPassword 显示切换按钮 | `showPassword=true` 时 input type 为 password 且有 toggle button |
| 17 | 切换密码可见性 | 点击 toggle 后 type 在 password/text 间切换 |
| 18 | 再次切换恢复隐藏 | 第二次点击后 type 恢复为 password |

### 安全属性

| # | 用例 | 测试要点 |
|---|------|---------|
| 19 | password 类型设置 autocomplete="off" | `type="password"` 时 input 有 `autocomplete="off"` |
| 20 | password 类型设置 spellcheck="false" | `type="password"` 时 input 有 `spellcheck="false"` |
| 21 | password 类型设置 autocorrect="off" | `type="password"` 时 input 有 `autocorrect="off"` |

---

## 6. escapeHtml 工具函数（7 个）

`tests/utils/escape.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 转义 & | `&` → `&amp;` |
| 2 | 转义 < > | `<script>` → `&lt;script&gt;` |
| 3 | 转义 " | `"` → `&quot;` |
| 4 | 转义 ' | `'` → `&#039;` |
| 5 | 组合转义 | `<img src="x" onerror='alert(1)'>` 全部转义 |
| 6 | 无特殊字符不变 | 普通文本原样返回 |
| 7 | 空字符串 | 返回空字符串 |

---

## 7. useNotification XSS 防护（4 个）

`tests/composables/useNotification.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染通知标题 | title 正常显示 |
| 2 | 标题 XSS 防护 | `<img onerror=...>` 作为 title 时被转义为纯文本，不创建 img 元素 |
| 3 | 消息 XSS 防护 | `<script>` 作为 message 时被转义为纯文本，不创建 script 元素 |
| 4 | 不会双重转义 | `Hello & World` 正常显示 & 符号 |

---

## 8. useMessageBox（4 个）

`tests/composables/useMessageBox.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 标题 XSS 防护 | `<b>title</b>` 作为 title 时被转义为纯文本，不创建 b 元素 |
| 2 | 消息 XSS 防护 | `<script>` 作为 message 时被转义为纯文本，不创建 script 元素 |
| 3 | 按钮文字安全 | 默认按钮文字为"确定"/"取消" |
| 4 | 关闭停在淡出终态 | 点取消后遮罩仍在，`animation-fill-mode` 为 forwards；`animationend` 后才移除 |

---

## 9. EPagination（12 个）

`tests/components/pagination.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染根节点 | `[data-slot="pagination-wrapper"]` 存在 |
| 2 | 渲染分页主体 | 传入 total 后 `[data-slot="pagination"]` 存在 |
| 3 | 显示总数 | `showTotal` 时文案含「共 N 条」 |
| 4 | 默认不显示总数 | `showTotal=false` 时无「共 N 条」 |
| 5 | 条数切换器 | `showSizeChanger` 时出现 `[data-slot="pagination-size-changer"]` |
| 6 | 条数选项由调用方传入 | `pageSizes: [10, 20, 50]` 渲染对应 option |
| 7 | 禁用态 | `disabled` 时 wrapper 含 `pointer-events-none` |
| 8 | 跳转输入 | `jumper` 时出现「前往 / 页」 |
| 9 | 默认无跳转 | `jumper=false` 时无 jumper |
| 10 | 无首页/末页双箭头 | `[data-slot="pagination-first/last"]` 不渲染 |
| 11 | 保留上一页/下一页 | previous / next slot 仍在 |
| 12 | 省略号 + 末页数字 | 总页数超出窗口时出现 ellipsis 且含末页页码 |
| 13 | simple 模式 | 显示「当前 / 总页」，隐藏 sizes / jumper / 页码 |
| 14 | full 模式忽略窄屏 | 375px 仍渲染 size changer |
| 15 | auto 窄屏简版 | 375px 走 simple |

---

## 10. useEuiMobile（4 个）

`tests/composables/useEuiMobile.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 默认断点 | `DEFAULT_MOBILE_BREAKPOINT === 767` |
| 2 | 窄屏为 true | 视口 375 → true |
| 3 | 宽屏为 false | 视口 1024 → false |
| 4 | 覆盖断点 | 视口 800 + breakpoint 900 → true |

## 11. EAdminLayout 手机抽屉（10 个）

`tests/components/admin-layout.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 桌面占位侧栏 | 1024px 存在 docked sidebar |
| 2 | 窄屏不占位 | 375px 根下无 docked sidebar |
| 3 | 汉堡切抽屉 | 375px 点击 trigger emit `update:mobileOpen` |
| 4 | 不误切 collapsed | 375px 点击不 emit `update:collapsed` |
| 5 | 受控打开渲染 Sheet | `mobileOpen=true` 时 document 有 sheet-content |
| 6 | 点菜单关抽屉 | emit `update:mobileOpen` false |
| 7 | mobileMode=none | 375px 仍 docked |
| 8 | 汉堡点击后抽屉保持打开 | pointerdown+click 后只 emit mobileOpen true，不被 outside 立刻关掉 |
| 9 | content 叠在 overlay 之上 | overlay / content 用 ConfigProvider.zIndex（默认 2000 / 2001） |
| 10 | 抽屉打开藏顶栏 header 槽 | `invisible`，用户名不叠关闭钮 |

---

## 12. reka-ui 2.10 对齐（10 个）

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | EDialog 默认关闭卸 overlay | `tests/components/dialog.test.ts` attachTo body，open true→false 后 overlay 为 null |
| 2 | EDialog destroyOnClose=false 保留 overlay | 关闭后 document 仍有 `[data-slot="dialog-overlay"]` |
| 3 | EDialog 无 description 补 sr-only | 打开后有 `[data-slot="dialog-description"].sr-only` |
| 4 | EDialog 关闭瞬间不卸 body | 收起动画前 `#dlg-slot-body` 仍在 content 里 |
| 5 | EDrawer 默认关闭卸 overlay | `tests/components/drawer.test.ts` |
| 6 | EDrawer destroyOnClose=false 保留 overlay | 同上 |
| 7 | EDrawer 关闭瞬间不卸 body | 收起动画前槽内容仍在 |
| 8 | EFormDialog 打开有 DialogDescription | `tests/components/form-dialog.test.ts` |
| 9 | EHoverCard enableTouch | `tests/components/hover-card.test.ts` |
| 10 | EConfigProvider teleportTo | `tests/components/config-provider.test.ts` |

---

## EFormDialog 提交与默认 footer（14 个）

`tests/components/form-dialog.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | loading 阻止 Esc | loading 时无关闭事件，结束后 Esc 正常关闭 |
| 2 | loading 阻止遮罩关闭 | loading 时保留弹层，结束后遮罩正常关闭 |
| 3 | loading 隐藏 X | 结束后恢复 X 并能关闭 |
| 4 | loading 禁用取消与确认 | 无取消、确认、关闭事件；结束后取消正常关闭 |
| 5 | loading 阻止重复确认 | 首次确认后进入 loading，忽略重复点击；结束后可重试 |
| 6 | loading 允许父组件关闭 | open=false 仍正常卸载遮罩，不触发取消 |
| 7 | confirmDisabled | 仅禁确认，handler 同步阻止无效确认，恢复后可确认 |
| 8 | description | 可见说明与 aria-describedby 指向一致 |
| 9 | footer-leading | 前置操作位于默认取消、确认之前，默认确认仍工作 |
| 10 | footer 整体覆盖 | 自定义 footer 替换前置槽和默认按钮 |
| 11 | 原生 form 关联 | 外部按钮 form 指向真实 EForm，点击只产生一次表单 submit，不派发 confirm |
| 12 | 关联 form 且 loading | 禁用时不提交，恢复后正常提交且无 confirm |
| 13 | 关联 form 且 confirmDisabled | 业务禁用时不提交，恢复后正常提交且无 confirm |
| 14 | 无 form 兼容 | 普通 button，无 form owner，确认仍派发 confirm |

---

## 13. EForm 字段关联与边输边校（10 个）

`tests/components/form.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 挂载空字段无红字 | 无 `[data-slot="form-message"]` |
| 2 | 密码输入不足最小长度立即出错误 | 输入 `a` 后文案含「密码至少 8 位」 |
| 3 | 改到合法后错误消失 | 从 `a` 改到 8 位后无 form-message |
| 4 | 确认密码已填时改密码提示不一致 | `return new Error(...)` 必须显示，不能被 vee-validate 当成通过 |
| 5 | 确认密码为空时改密码不出确认错误 | 未触碰的确认栏保持干净 |
| 6 | 提交空表单仍拦截并显示必填 | native submit 出「请输入密码」 |
| 7 | 标签真实关联输入 | 整个表单 id 唯一，每个 label.control 指向对应原生 input |
| 8 | 错误描述保留辅助说明 | aria-describedby 合并调用方帮助文本与错误消息；字段生成 id 优先，label 关联保持有效 |
| 9 | clearValidate 保留草稿 | 清除当前错误、aria-invalid、aria-describedby，输入与 model 不变，再次校验仍正常拦截 |
| 10 | clearValidate 清自定义/未挂载/嵌套错误 | 清除字段多条错误及无控件的字段错误，保留模型中的草稿、0、false 和空串 |

---

## EFormItem 管理字段关联（11 个）

`tests/components/form-field-controls.test.ts`

| # | 用例 | 测试要点 |
|---|------|---------|
| 1–9 | 开关、单选/多选下拉、数字两种按钮布局、日期/日期区间/月份/年份 | 每种渲染两个字段，label.control 指向真实按钮或 input；所有 ID 唯一；校验错误 aria-invalid 与 aria-describedby 指向本字段消息；clearValidate 后移除错误和过期 aria 引用 |
| 10–11 | 日期弹层在表单内与表单外 | 打开弹层后 aria-labelledby 始终指向真实触发按钮；独立日期组件保留 Reka 默认 ID |

---

## 14. useFormField / ETable P0P1

`foundations/web/eui/tests/components/table.test.ts` 覆盖窄屏整行插槽和行点击、默认无文字、48px 选择列、动态提示、选中行背景、自定义文字点击、全选与半选、加载禁用、固定列偏移和定宽表格的剩余宽度分配。

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 表单外 useFormField 为 null | `tests/composables/useFormField.test.ts` 不抛错 |
| 2 | FormItem 内能读 id | probe `data-inside=true` |
| 3 | 校验失败 Input 有 aria-invalid | EForm validate 后 input 带 aria-describedby |
| 4 | ETable virtual 仍渲染表头 | `virtual=true` 时 table / container 存在 |
| 5 | ESheet 打开 overlay 高于顶栏 | overlay zIndex 2000，content 2001 |
| 6 | ETable 默认 w-full | 无 `w-max`，长文案不撑破容器 |
| 7 | ETable 数字列宽写 minWidth | 160+120 → style `min-width: 280px` |
| 8 | 默认 scroll 窄屏仍是表 | 无 `table-stack`，有 `table` |
| 9 | stack + 桌面仍是表 | `mobileLayout=stack` 且 1024 宽 → `table` |
| 10 | stack + 窄屏出卡片 | 无 `table`，有 `table-stack` / `table-stack-item` |
| 11 | 卡片含列 title 与单元格值 | 同时有「因子逻辑」和行数据 |
| 12 | `#cell-*` 在卡片生效 | 插槽内容出现在对应卡片 |
| 13 | 整卡点击 emit `row-click` | |
| 14 | `#actions` 在卡片底且不冒泡 | 点操作不触发 `row-click` |
| 15 | 长文本换行 | stack 无 `whitespace-nowrap`，有 `break-words` |
| 16 | stack + virtual 窄屏不崩 | 渲染卡片，无 virtual spacer |
| 17 | 桌面单元格锁列宽 | td 有 `width`/`max-width` 与 `overflow-hidden`，长文本不画进邻列 |
| 18 | 窄屏横滑按内容撑开 | 表 `width: max-content` + `table-layout: auto`，td 只有 `min-width`，容器 `overflow-auto` |

---

## 15. 弹框遮罩表面（4 个）

`tests/components/dialog-overlay.test.ts`

EDialog 从 2.1.0 起是 `bg-black/30 backdrop-blur-sm`。确认框和命令式 MessageBox 必须同一套，不能回到 `bg-black/80`。

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | EDialog | overlay 含 `bg-black/30` 与 `backdrop-blur-sm` |
| 2 | EAlertDialog | 与 EDialog 相同，不含 `bg-black/80` |
| 3 | EConfirmDialog | 与 EDialog 相同 |
| 4 | useMessageBox | 与 EDialog 相同 |

---

## 16. EToggleGroupItem 开关按钮组子项（6 个）

`tests/components/toggle-group.test.ts`

2.6.0 新增：EToggleGroup 此前只能装布尔 EToggle，无 value 概念，无法做互斥切换；本组件桥接 reka-ui ToggleGroupItem 补齐。

| # | 用例 | 测试要点 |
|---|------|---------|
| 1 | 渲染 item 元素并透传 value | `[data-slot="toggle-group-item"]` 带 `value` 属性 |
| 2 | 选中态 data-state 与点击切换 | 命中项 `on` 其余 `off`；点击后切换 |
| 3 | single 模式点击发 update:modelValue | emitted 值为被点项 value |
| 4 | 点击 disabled 项不发事件 | update:modelValue 为 undefined |
| 5 | 继承组 variant/size 并落 data 属性 | `data-variant` / `data-size` + 对应尺寸 class |
| 6 | 自定义 class 生效 | item class 含自定义类 |

---

## 17. EDatePicker 国际化与交互（31 个）

`tests/components/date-picker.test.ts`

| 用例 | 数量 | 测试要点 |
|------|------|---------|
| 触发按钮、自定义占位、禁用、图标 | 4 | 保留原有渲染契约 |
| 窄容器区间选择 | 1 | 区间按钮最小宽度不超过筛选弹窗可用宽度 |
| 无 Provider 的默认文案 | 4 | date/month/year 为「请选择日期」，daterange 为「开始日期 至 结束日期」 |
| 默认 Provider 文案 | 4 | 四种模式统一默认中文 |
| Provider 文案覆盖 | 4 | 日期占位、区间起止、分隔符读取 locale |
| 运行期局部覆盖 | 1 | 更新 Provider 后立即刷新；未覆盖键仍用默认中文 |
| 显式日期占位优先 | 3 | date/month/year 显式文案与空串优先于 Provider |
| 显式区间占位和分隔符优先 | 1 | 起止和分隔符显式文案与空串优先 |
| 已选值清空 | 4 | 四种模式正确派发 undefined，清空恢复中文占位 |
| 已选区间分隔符 | 1 | locale 分隔符用于已选值，显式 prop 优先 |
| 真实单日选择与清空 | 1 | 点击日期派发 ISO 值和 change；清空恢复 Provider 文案 |
| 真实区间选择与清空 | 1 | 起点不派发完整值，悬停并点击终点后派发区间；清空恢复 Provider 文案 |
| 月、年面板选择 | 2 | 真实单元格渲染与 YYYY-MM / YYYY 选值格式 |

关联回归：`tests/components/config-provider.test.ts`、`tests/components/time-picker.test.ts`、`tests/components/upload.test.ts`、`tests/components/sheet.test.ts` 与日期测试合计 65 个，覆盖共享 `useConfigProvider` 消费组件。

---

## EMenu 菜单（10 个）

`tests/components/menu.test.ts`

| 用例 | 数量 | 测试要点 |
|---|---:|---|
| 容器、菜单项和宽度 | 3 | 渲染导航、菜单项及容器宽度 |
| 禁用、选择和高亮 | 3 | 禁用状态、选择事件和当前项样式 |
| 子项激活展开与手动折叠 | 1 | 选中子项时展开父级；允许折叠，后续选中变化再展开 |
| 折叠与嵌套交互 | 3 | 折叠时隐藏文案、嵌套项展示和父子点击行为 |

---

## 回测检查清单

```bash
# 1. 全量测试
cd foundations/web/eui && pnpm vitest run

# 2. 期望结果
# Test Files  89 passed (89)
# Tests       816 passed (816)

# 3. 单模块测试（调试用）
pnpm vitest run tests/utils/cn.test.ts
pnpm vitest run tests/components/dialog.test.ts
pnpm vitest run tests/components/drawer.test.ts
pnpm vitest run tests/components/select.test.ts
pnpm vitest run tests/components/form-dialog.test.ts
```

## 4.0.0 统一回归

foundations/web/eui/tests/entries.test.ts 验证子入口隔离。运行 pnpm --dir foundations/web/eui test 覆盖全部模块，构建后运行 pnpm --dir foundations/web/eui smoke:pack 验证安装包、类型、SSR 和首屏依赖。

- foundations/web/eui/docs/admin/TEST_CASES.md
- foundations/web/eui/docs/kit/TEST_CASES.md
- foundations/web/eui/docs/payment/TEST_CASES.md
- foundations/web/eui/tests/admin/TEST_CASES.md
- foundations/web/eui/tests/admin/components/TEST_CASES.md
- foundations/web/eui/tests/auth/TEST_CASES.md
