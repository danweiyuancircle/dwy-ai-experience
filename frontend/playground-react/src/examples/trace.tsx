import { ETrace } from '@dwydev/eui-react'

export default function ETraceDemo() {
  return <div className="w-full max-w-md">
    <ETrace items={[
      {id:'a', title:'文件解析', status:'success', detail:'预览样例，三张图片', duration:'120 ms'},
      {id:'b', title:'检查分辨率', status:'warning', detail:'一张作品低于 300 DPI'},
      {id:'c', title:'等待印刷确认', status:'pending'}
    ]}/>
  </div>
}
