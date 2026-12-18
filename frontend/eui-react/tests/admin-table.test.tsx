// @vitest-environment jsdom
import { act } from 'react'
import { createRoot } from 'react-dom/client'
import { expect, it, vi } from 'vitest'
import { EPageTable } from '../src/admin/table'

it('分页全选仅操作本页，键盘调整行顺序不改变原数组，数据减少时校正页码', () => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  const host = document.body.appendChild(document.createElement('div'))
  const root = createRoot(host)
  const data = Array.from({ length: 11 }, (_, i) => ({ id: i + 1 }))
  const reorder = vi.fn()
  const render = (rows: typeof data) => act(() => {
    root.render(<EPageTable data={rows} columns={[{ key: 'id', title: '编号' }]} rowKey="id" selectable onReorder={reorder}/>)
  })
  const button = (label: string) => host.querySelector<HTMLButtonElement>('[aria-label="' + label + '"]')!
  try {
    render(data)
    act(() => { button('调整第 1 行顺序').dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true })) })
    expect(reorder.mock.calls[0]![0][0].id).toBe(2)
    expect(data[0].id).toBe(1)
    act(() => button('全选本页').click())
    expect(host.querySelectorAll('tbody [aria-checked=true]')).toHaveLength(10)
    act(() => button('下一页').click())
    expect(host.querySelectorAll('tbody [aria-checked=true]')).toHaveLength(0)
    expect(host.textContent).toContain('已选 10')
    render(data.slice(0, 1))
    expect(host.textContent).toContain('已选 1 ')
    expect(button('下一页').disabled).toBe(true)
  } finally {
    act(() => root.unmount())
    host.remove()
    vi.unstubAllGlobals()
  }
})

it('远程分页原样显示当前页，仅通知宿主翻页，跨页保留选择并禁用本地排序和拖动', () => {
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT', true)
  const host = document.body.appendChild(document.createElement('div'))
  const root = createRoot(host)
  const onChange = vi.fn()
  const render = (page: number) => act(() => {
    root.render(<EPageTable data={[{id:page}]} columns={[{key:'id', title:'编号', sortable:true}]}
      rowKey="id" selectable pageSizes={[1,20,50]} onReorder={vi.fn()} pagination={{page, pageSize:1, total:3, onChange}}/>)
  })
  const button = (label: string) => host.querySelector<HTMLButtonElement>('[aria-label="' + label + '"]')!
  try {
    render(1)
    act(() => button('全选本页').click())
    expect(button('调整第 1 行顺序')).toBeNull()
    expect(host.querySelector('th[aria-sort]')).toBeNull()
    act(() => button('下一页').click())
    expect(onChange).toHaveBeenCalledWith(2,1)
    expect(host.querySelector('tbody')!.textContent).toBe('1')
    render(2)
    expect(host.querySelector('tbody')!.textContent).toBe('2')
    expect(host.textContent).toContain('已选 1 / 共 3')
    act(() => button('全选本页').click())
    expect(host.textContent).toContain('已选 2 / 共 3')
  } finally {
    act(() => root.unmount())
    host.remove()
    vi.unstubAllGlobals()
  }
})

it('后台滚动时表头跟随内容区，偏移不会超出表格底部',()=>{
  vi.stubGlobal('IS_REACT_ACT_ENVIRONMENT',true)
  const host=document.body.appendChild(document.createElement('div'))
  vi.stubGlobal('ResizeObserver',class {observe(){} disconnect(){}})
  host.dataset.slot='admin-content'
  const root=createRoot(host)
  try{
    act(()=>root.render(<EPageTable rowKey="id" data={[{id:1}]} columns={[{key:'id',title:'编号'}]}/>))
    const table=host.querySelector('table')!
    const head=table.tHead!
    const rect=(top:number,height:number)=>new DOMRect(0,top,200,height)
    host.getBoundingClientRect=()=>rect(60,400)
    head.getBoundingClientRect=()=>rect(0,36)
    for(const [top,offset] of [[80,0],[20,40],[-380,364]]){
      table.getBoundingClientRect=()=>rect(top,400)
      host.dispatchEvent(new Event('scroll'))
      expect(head.style.translate).toBe('0 '+offset+'px')
    }
  }finally{
    act(()=>root.unmount())
    host.remove()
    vi.unstubAllGlobals()
  }
})
