// @vitest-environment jsdom
import { act } from 'react'
import { createRoot, type Root } from 'react-dom/client'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import { ECalendar, ERangeCalendar, EConfirmDialog, EFormDialog, EPagination, ETable, ETree, ETransfer, EUpload } from '../src/scenes'
import { EInfiniteScroll, EResizable, EMenubar, EScrollArea, ESheet } from '../src/scenes'
import { EDatePicker, EForm } from '../src/scenes'

let root: Root
let mount: HTMLDivElement
beforeEach(() => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  mount = document.body.appendChild(document.createElement('div'))
  root = createRoot(mount)
})
afterEach(() => {
  act(() => root.unmount())
  mount.remove()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

it('分栏支持键盘调整，保留两侧最小宽度', async () => {
  // jsdom 没有布局引擎。固定两块面板宽度，交由真实分栏组件处理键盘和边界。
  vi.stubGlobal('ResizeObserver', class { observe() {} unobserve() {} disconnect() {} })
  vi.spyOn(HTMLElement.prototype, 'offsetWidth', 'get').mockReturnValue(200)
  await act(async () => root.render(<EResizable first="起始" second="末尾" defaultSize={50}/>))
  const handle = mount.querySelector('[role=separator]')!
  expect(handle.getAttribute('aria-valuenow')).toBe('50')
  await act(async () => { handle.dispatchEvent(new KeyboardEvent('keydown', {key:'ArrowRight', bubbles:true})) })
  expect(Number(handle.getAttribute('aria-valuenow'))).toBeGreaterThan(50)
  await act(async () => { handle.dispatchEvent(new KeyboardEvent('keydown', {key:'End', bubbles:true})) })
  expect(handle.getAttribute('aria-valuenow')).toBe('90')
})

it('滚动加载失败不循环重试，手动重试后可结束', async () => {
  const load = vi.fn().mockRejectedValueOnce(new Error('暂时无法读取')).mockResolvedValue(undefined)
  await act(async () => root.render(<EInfiniteScroll hasMore onLoadMore={load}>列表</EInfiniteScroll>))
  await act(async () => mount.querySelector('button')!.click())
  expect(mount.textContent).toContain('暂时无法读取')
  expect(load).toHaveBeenCalledTimes(1)
  await act(async () => mount.querySelector('button')!.click())
  expect(load).toHaveBeenCalledTimes(2)
  await act(async () => root.render(<EInfiniteScroll hasMore={false} onLoadMore={load}>列表</EInfiniteScroll>))
  expect(mount.querySelector('button')).toBeNull()
})

it('菜单栏支持键盘打开与触发操作', async () => {
  const run = vi.fn()
  await act(async () => root.render(<EMenubar menus={[{label:'文件',items:[{label:'查看',onSelect:run}]}]}/>))
  await act(async () => { mount.querySelector('button')!.dispatchEvent(new KeyboardEvent('keydown', {key:'Enter', bubbles:true})) })
  await act(async () => document.querySelector<HTMLElement>('[role=menu] [role=menuitem]')!.click())
  expect(run).toHaveBeenCalledTimes(1)
})

it('日期控件和表单都用浮层触发器，保留本地日期、清空和表单值', async () => {
  const onChange = vi.fn()
  await act(async () => root.render(<>
    <form><EDatePicker defaultValue="2024-02-29" name="day" onChange={onChange}/></form>
    <EForm fields={[{name:'day', label:'预约日期', type:'date'}]} onSubmit={vi.fn()}/>
  </>))
  const form = mount.querySelector('form')!
  expect(mount.querySelectorAll('button[aria-haspopup="dialog"]')).toHaveLength(2)
  expect(new FormData(form).get('day')).toBe('2024-02-29')
  const trigger = form.querySelector('button')!
  await act(async () => trigger.dispatchEvent(new KeyboardEvent('keydown', {key:'Delete', bubbles:true})))
  expect(new FormData(form).get('day')).toBe('')
  expect(onChange).toHaveBeenCalledWith('')
  await act(async () => form.reset())
  expect(new FormData(form).get('day')).toBe('2024-02-29')
  expect(trigger.textContent).toBe('2024/02/29')
  expect(onChange).toHaveBeenCalledTimes(1)
})

it('闰年日期按本地日历跨月移动，焦点跟随方向键', async () => {
  const onChange = vi.fn()
  await act(async () => root.render(<ECalendar defaultValue={new Date(2024, 1, 29)} onChange={onChange}/>))
  const day = mount.querySelector<HTMLButtonElement>('button[data-selected-single=true]')!
  await act(async () => day.focus())
  await act(async () => { day.dispatchEvent(new KeyboardEvent('keydown', {key:'ArrowRight', bubbles:true})) })
  expect(document.activeElement?.textContent).toBe('1')
  await act(async () => (document.activeElement as HTMLButtonElement).click())
  expect(onChange).toHaveBeenCalledWith(new Date(2024, 2, 1))
})

it('逆序点击得到从早到晚的日期区间', async () => {
  const onChange = vi.fn()
  await act(async () => root.render(<ERangeCalendar defaultValue={{from:new Date(2025, 1, 12)}} onChange={onChange}/>))
  await act(async () => mount.querySelector<HTMLButtonElement>('[aria-label="2025年2月3日"]')!.click())
  expect(onChange).toHaveBeenCalledWith({from: new Date(2025, 1, 3), to: new Date(2025, 1, 12)})
})

it('展开树后选择子项，穿梭框按值移动', async () => {
  const onChange = vi.fn()
  const options = [{value:'quick',label:'入门'}]
  await act(async () => root.render(<>
    <ETree items={[{value:'docs',label:'文档',children:options}]} onChange={onChange}/>
    <ETransfer options={options} onChange={onChange}/>
  </>))
  await act(async () => mount.querySelector<HTMLButtonElement>('button[aria-expanded]')!.click())
  await act(async () => Array.from(mount.querySelectorAll('button')).find(el => el.textContent === '入门')!.click())
  expect(onChange).toHaveBeenCalledWith('quick')
  await act(async () => mount.querySelector<HTMLButtonElement>('[role=checkbox]')!.click())
  await act(async () => mount.querySelector<HTMLButtonElement>('[aria-label="加入已选"]')!.click())
  expect(onChange).toHaveBeenLastCalledWith(['quick'])
})

it('保留失败表单，校验通过且重试成功后关闭', async () => {
  const save = vi.fn().mockRejectedValueOnce(new Error('重名')).mockResolvedValue(undefined)
  await act(async () => root.render(<EFormDialog title="编辑" trigger={<button>打开</button>}
    fields={[{name: 'title', label: '名称', required: true}]} initialValues={{title: '示例'}} onSubmit={save}/>))
  await act(async () => mount.querySelector('button')!.click())
  const form = document.querySelector('form')!
  expect(form.querySelector('[data-slot=field-label]')?.textContent).toContain('名称')
  await act(async () => form.requestSubmit())
  expect(document.querySelector('[role=alert]')?.textContent).toBe('重名')
  expect(form.querySelector('input')?.value).toBe('示例')
  await act(async () => form.requestSubmit())
  expect(save).toHaveBeenCalledWith({title: '示例'})
  expect(document.querySelector('[role=dialog]')).toBeNull()
})

it('取消不提交，连续点击只触发一次确认', async () => {
  let finish!: () => void
  const confirm = vi.fn(() => new Promise<void>(resolve => { finish = resolve }))
  await act(async () => root.render(<EConfirmDialog title="继续？" trigger={<button>打开</button>} onConfirm={confirm}/>))
  const open = () => act(async () => mount.querySelector('button')!.click())
  await open()
  await act(async () => Array.from(document.querySelectorAll('button')).find(el => el.textContent === '取消')!.click())
  expect(confirm).not.toHaveBeenCalled()
  await open()
  expect(document.querySelector('[role=alertdialog]')).toBeTruthy()
  const submit = document.querySelector<HTMLButtonElement>('button[type=submit]')!
  await act(async () => { submit.click(); submit.click() })
  expect(confirm).toHaveBeenCalledTimes(1)
  await act(async () => finish())
  expect(document.querySelector('[role=alertdialog]')).toBeNull()
})

it('非末页可前进，首份数据为空时显示空态', async () => {
  const change = vi.fn()
  await act(async () => root.render(<>
    <ETable<{id: number}> rowKey="id" columns={[{key:'id',title:'编号'}]} data={[]}/>
    <EPagination page={1} pageSize={10} total={31} onChange={change}/>
  </>))
  expect(mount.querySelector('[data-slot=table]')).toBeTruthy()
  expect(mount.querySelector('[data-slot=pagination]')).toBeTruthy()
  expect(mount.textContent).toContain('暂无数据')
  expect(mount.querySelector('[aria-label="上一页"]')?.hasAttribute('disabled')).toBe(true)
  await act(async () => mount.querySelector<HTMLButtonElement>('[aria-label="下一页"]')!.click())
  expect(change).toHaveBeenCalledWith(2)
})

it('文件超限时不给应用传递无效文件', async () => {
  const change = vi.fn()
  await act(async () => root.render(<EUpload maxSize={1} onChange={change}/>))
  const el = mount.querySelector('input')!
  Object.defineProperty(el, 'files', {value:[new File(['ab'], 'a.txt')]})
  await act(async () => { el.dispatchEvent(new Event('change', {bubbles:true})) })
  expect(change).not.toHaveBeenCalled()
  expect(mount.querySelector('[role=alert]')).toBeTruthy()
})

it('排序不改原数组，选择按稳定行键返回', async () => {
  const data = [{id: 20}, {id: 3}]
  const selected = vi.fn()
  await act(async () => root.render(<ETable rowKey="id" columns={[{key:'id',title:'编号',sortable:true}]}
    data={data} selectable onSelectionChange={selected}/>))
  await act(async () => mount.querySelector<HTMLButtonElement>('th button')!.click())
  expect(mount.querySelector('tbody tr')?.textContent).toBe('3')
  expect(data[0]?.id).toBe(20)
  await act(async () => mount.querySelector<HTMLButtonElement>('tbody [role=checkbox]')!.click())
  expect(selected).toHaveBeenCalledWith([3])
})

it('宿主关闭后重新打开，旧请求结束时不再关闭新弹窗', async () => {
  let finish!: () => void
  const pending = new Promise<void>(resolve => { finish = resolve })
  const change = vi.fn()
  const show = (open:boolean) => act(async () => root.render(<EFormDialog title="更新" fields={[]} open={open}
    onOpenChange={change} onSubmit={() => pending}/>))
  await show(true)
  await act(async () => document.querySelector('form')!.requestSubmit())
  await show(false)
  await show(true)
  await act(async () => finish())
  expect(change).not.toHaveBeenCalled()
  expect(document.querySelector('[role=dialog]')).toBeTruthy()
})

it('侧栏和滚动区域使用官方组件，关闭后焦点返回入口', async () => {
  await act(async () => root.render(<ESheet title="使用说明" trigger={<button>打开</button>}>
    <EScrollArea label="说明内容">正文</EScrollArea>
  </ESheet>))
  const trigger = mount.querySelector('button')!
  await act(async () => trigger.click())
  expect(document.querySelector('[data-slot=sheet-content] [data-slot=scroll-area]')?.textContent).toContain('正文')
  await act(async () => {
    document.dispatchEvent(new KeyboardEvent('keydown', {key:'Escape', bubbles:true}))
    await new Promise(resolve => setTimeout(resolve, 0))
  })
  await vi.waitFor(() => expect(document.activeElement).toBe(trigger))
})

it('配置表单保留原字段名、校验和禁用字段提交规则', async () => {
  const save = vi.fn()
  await act(async () => root.render(<EForm fields={[
    {name:'book.title', label:'标题', required:true},
    {name:'locked', label:'只读', disabled:true}
  ]} initialValues={{'book.title':'   ', locked:'原值'}} onSubmit={save}/>))
  const form = mount.querySelector('form')!
  await act(async () => form.requestSubmit())
  expect(save).not.toHaveBeenCalled()
  expect(form.textContent).toContain('请填写标题')
  const input = form.querySelector('input')!
  expect(document.activeElement).toBe(input)
  await act(async () => {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')!.set!.call(input, '新标题')
    input.dispatchEvent(new Event('input', {bubbles:true}))
  })
  await act(async () => form.requestSubmit())
  expect(save).toHaveBeenCalledWith({'book.title':'新标题'})
})
