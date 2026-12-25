import test from 'node:test'
import assert from 'node:assert/strict'
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'

const root = join(import.meta.dirname, '..')

function readJson(rel) {
  return JSON.parse(readFileSync(join(root, rel), 'utf8'))
}

test('package.json and dsh.plugin.json align on v0.1.3 and zero-intrusion skill contribution', () => {
  const pkg = readJson('package.json')
  const manifest = readJson('dsh.plugin.json')

  assert.equal(pkg.name, 'dsh-re-skills')
  assert.equal(pkg.version, '0.1.3')
  assert.equal(pkg.version, manifest.version)
  assert.equal(pkg.icon, './assets/logo.svg')
  assert.equal(manifest.icon, './assets/logo.svg')
  assert.equal(existsSync(join(root, pkg.icon)), true)
  assert.equal(pkg.dsh.id, 'dsh-re-skills')
  assert.equal(pkg.dsh.bundle.patch, './cordis.patch.yml')
  assert.equal(pkg.dsh.compatibility.dsh, '>=0.2.2-rc.1')
  assert.deepEqual(manifest.contributes.tools, [])
  assert.deepEqual(manifest.contributes.skills, ['re-triage'])
})

test('cordis.patch.yml is purely additive and does not touch IG5 or official plugins', () => {
  const raw = readFileSync(join(root, 'cordis.patch.yml'), 'utf8')
  const activeLines = raw
    .split(/\r?\n/)
    .filter((line) => !line.trim().startsWith('#'))
    .join('\n')
  assert.match(activeLines, /- insert:/)
  assert.match(activeLines, /id:\s*dsh-re-skills/)
  assert.match(activeLines, /name:\s*dsh-re-skills/)
  assert.doesNotMatch(activeLines, /dsh-infinite-gen-5/)
  assert.doesNotMatch(activeLines, /disabled:\s*true/)
})

test('locale zh.json and en.json declare identical config keys', () => {
  const zh = readJson('locale/zh.json')
  const en = readJson('locale/en.json')

  assert.deepEqual(Object.keys(zh.config).sort(), Object.keys(en.config).sort())
  assert.deepEqual(Object.keys(zh.config).sort(), [
    'autoExtractTools',
    'prependDieToPath',
    'registerSlashCommand',
  ])
})

test('SKILL.md, playbooks, references, and cases contain no personal H: drive leaks', () => {
  const skillDir = join(root, 'skills', 're-triage')
  const targets = [
    join(skillDir, 'SKILL.md'),
    ...readdirSync(join(skillDir, 'playbooks')).map((f) => join(skillDir, 'playbooks', f)),
    ...readdirSync(join(skillDir, 'references')).map((f) => join(skillDir, 'references', f)),
    ...readdirSync(join(skillDir, 'cases')).map((f) => join(skillDir, 'cases', f)),
  ]

  for (const file of targets) {
    if (!file.endsWith('.md')) continue
    const text = readFileSync(file, 'utf8')
    assert.doesNotMatch(text, /H:\\\\?逆向及开发源码项目/i, `H: archive leak in ${file}`)
    assert.doesNotMatch(text, /H:\\_恢复_H盘/i, `H: recovery leak in ${file}`)
  }
})
