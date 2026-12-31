import fs from 'fs-extra'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

/** 旧模板未附带迁移表时，沿用随 CLI 发布的历史映射。只扩展已启用的名称。 */
export async function loadSkillMigrations(sourceDir, skills) {
  const file = path.join(sourceDir, 'skill-migrations.json')
  const bundled = fileURLToPath(new URL('../templates/ai-tools/skill-migrations.json', import.meta.url))
  const mappings = await fs.readJson(await fs.pathExists(file) ? file : bundled)
  const valid = name => typeof name === 'string' && /^[\p{L}\p{N}_-]+$/u.test(name)
  if (!mappings || typeof mappings !== 'object' || Array.isArray(mappings)) throw new Error('Skill 迁移表格式无效')
  for (const [name, targets] of Object.entries(mappings)) {
    if (!valid(name) || !Array.isArray(targets) || !targets.length || !targets.every(valid)) {
      throw new Error(`Skill 迁移规则无效：${name}`)
    }
  }
  const available = new Set(skills.map(skill => skill.name))
  const resolved = new Map()
  function resolve(name, ancestors) {
    if (available.has(name)) return [name]
    if (resolved.has(name)) return resolved.get(name)
    if (ancestors.has(name)) throw new Error(`Skill 迁移存在循环：${name}`)
    if (!Object.hasOwn(mappings, name)) throw new Error(`Skill 迁移目标不存在：${name}`)
    ancestors.add(name)
    const targets = new Set(mappings[name].flatMap(target => resolve(target, ancestors)))
    ancestors.delete(name)
    resolved.set(name, [...targets])
    return resolved.get(name)
  }
  return names => {
    for (const name of names) {
      if (!Object.hasOwn(mappings, name)) continue
      for (const target of resolve(name, new Set())) names.add(target)
    }
  }
}
