import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import test from 'node:test'
import { fileURLToPath } from 'node:url'

const script = fileURLToPath(new URL('../templates/ai-tools/skills/部署/dwy-docker/scripts/scan_images.sh', import.meta.url))

function scan(t, dockerfile, yaml, ...options) {
  const root = mkdtempSync(join(tmpdir(), 'dwy-images-'))
  t.after(() => rmSync(root, { recursive: true }))
  writeFileSync(join(root, 'Dockerfile'), dockerfile)
  writeFileSync(join(root, 'compose.yaml'), yaml)
  const result = spawnSync('bash', [script, root, ...options], { encoding: 'utf8' })
  assert.ifError(result.error)
  return result
}

test('识别浮动变体、未知标签和带端口的无标签镜像', t => {
  const result = scan(t, 'FROM --platform=linux/amd64 redis:7-alpine AS build\nFROM registry.example:5000/app',
    'image: "custom:dev"\nimage: nginx:latest')
  assert.equal(result.status, 1, result.stderr)
  assert.match(result.stdout, /critical: 2\b/)
  assert.match(result.stdout, /high:\s+2\b/)
  assert.match(result.stdout, /待核实/)
})

test('接受固定版本、阶段别名和完整摘要，拒绝截断摘要', t => {
  const digest = '@sha256:' + 'a'.repeat(64)
  const result = scan(t, 'FROM node:22.1-alpine AS build\nFROM build', 'image: base' + digest + '\nimage: base:nonroot' + digest)
  assert.equal(result.status, 0, result.stdout + result.stderr)
  assert.equal(scan(t, 'FROM app:1.2@sha256:abc\n', '').status, 1)
})

test('仅显式指定生产环境才提示缺少摘要', t => {
  for (const production of [false, true]) {
    const result = scan(t, 'FROM nginx:1.26.2\n', '', ...(production ? ['--production'] : []))
    assert.equal(result.status, 0, result.stderr)
    assert.equal(result.stdout.includes('[low]'), production)
  }
})
