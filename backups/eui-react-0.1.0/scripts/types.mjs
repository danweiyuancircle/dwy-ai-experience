/** CLI 的 @/ui 别名仅在库内生效，发布声明使用同目录相对路径。 */
import { readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const directory = 'dist/types/eui-react/src/ui'
for (const file of readdirSync(directory)) {
  const path = join(directory, file)
  const source = readFileSync(path, 'utf8')
  if (source.includes('@/ui/')) writeFileSync(path, source.replaceAll('@/ui/', './'))
}
