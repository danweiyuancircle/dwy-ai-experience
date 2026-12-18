import { ECarousel, EAspectRatio, EImage } from '@dwydev/eui-react'

export default function EMediaDemo() {
  const colors = ['#2549b3', '#ed693f', '#205448']
  return <div className="w-full max-w-md">
    <ECarousel aria-label="色彩练习" items={colors.map(color => {
      const art = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 90">
        <rect width="160" height="90" fill="${color}"/><circle cx="80" cy="45" r="26" fill="#eee8d6"/>
      </svg>`
      return <EAspectRatio ratio={16/9} key={color}>
        <EImage draggable={false} alt={'色彩练习 ' + color} src={'data:image/svg+xml,' + encodeURIComponent(art)} />
      </EAspectRatio>
    })}/>
  </div>
}
