import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import path from 'node:path'
import os from 'node:os'
import { fileURLToPath } from 'node:url'
import { scanSkills } from '../src/sync.js'
import { copySkillsToProjectPlatforms } from '../src/sync-global-skills.js'

const source = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../templates/ai-tools')
const names = ['dwy-dart', 'dwy-flutter-architecture', 'dwy-flutter', 'dwy-flutter-appkit']

test('Flutter 四个职责入口可发现，随同步安装后本地引用仍可访问', async t => {
  const skills = (await scanSkills(source)).filter(skill => names.includes(skill.name))
  assert.deepEqual(skills.map(skill => skill.name).sort(), [...names].sort())
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'dwy-flutter-skills-'))
  t.after(() => fs.rm(root, { recursive: true, force: true }))
  async function checkReferences(dir) {
    for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
      const file = path.join(dir, entry.name)
      if (entry.isDirectory()) await checkReferences(file)
      else if (entry.name.endsWith('.md')) {
        const content = await fs.readFile(file, 'utf8')
        for (const [, link] of content.matchAll(/\]\(([^)#]+\.md)(?:#[^)]*)?\)/g)) {
          if (!/^https?:/.test(link)) await fs.access(path.resolve(dir, link))
        }
      }
    }
  }
  for (const skill of skills) {
    const projectDir = path.join(root, skill.name)
    await copySkillsToProjectPlatforms({ projectDir, homeDir: path.join(root, 'home'), platforms: ['codex'], skills: [skill] })
    const installed = path.join(projectDir, '.agents/skills', skill.name)
    await checkReferences(installed)
    if (skill.name === 'dwy-flutter') {
      const entry = await fs.readFile(path.join(installed, 'SKILL.md'), 'utf8')
      assert.match(entry, /dwy-flutter-appkit/)
      assert.doesNotMatch(entry, /component_gallery|`EApp`|`liquid_glass_widgets`|`cupertino_ui`/)
    }
    if (skill.name === 'dwy-flutter-appkit') {
      const entry = await fs.readFile(path.join(installed, 'SKILL.md'), 'utf8')
      assert.match(entry, /flutter\/examples\/component_gallery/)
      assert.match(entry, /`liquid_glass_widgets`/)
      assert.match(entry, /`EApp`/)
      assert.match(entry, /`cupertino_ui`/)
      assert.doesNotMatch(entry, /`material_ui`|Material 3/)
    }
  }
})
