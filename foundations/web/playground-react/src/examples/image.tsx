import { EImage } from '@dwydev/eui-react'

export default function EImageDemo() {
  const art = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 90">
    <rect width="160" height="90" fill="#2549b3"/><circle cx="80" cy="45" r="26" fill="#eee8d6"/>
  </svg>`
  return <EImage className="w-full max-w-xs" alt="圆月" src={'data:image/svg+xml,' + encodeURIComponent(art)}/>
}
