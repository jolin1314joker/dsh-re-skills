import test from 'node:test'
import assert from 'node:assert/strict'

import { apply, mountPlugin } from '../src/index.js'

function createMockCtx() {
  const skills = new Map()
  const commands = new Map()
  const effects = []
  let disposedCount = 0

  const services = {
    skills: {
      register(def) {
        skills.set(def.name, def)
        return () => { skills.delete(def.name) }
      },
    },
    commands: {
      register(def) {
        commands.set(def.name, def)
        return () => { commands.delete(def.name) }
      },
    },
  }

  const ctx = {
    inject(names, fn) {
      const scope = { get: (n) => services[n] }
      const cleanup = fn(scope)
      return {
        dispose() {
          disposedCount++
          if (typeof cleanup === 'function') cleanup()
        },
      }
    },
    effect(fn) {
      effects.push(fn())
    },
  }

  return { ctx, skills, commands, getDisposedCount: () => disposedCount }
}

test('apply returns strictly undefined for Cordis compatibility', () => {
  const mock = createMockCtx()
  const ret = apply(mock.ctx, {
    autoExtractTools: false,
    prependDieToPath: false,
    registerSlashCommand: true,
  })
  assert.equal(ret, undefined)
  assert.deepEqual([...mock.skills.keys()], ['re-triage'])
  assert.deepEqual([...mock.commands.keys()], ['re'])
})

test('mountPlugin registers only re-triage skill and /re command, and disposes cleanly', async () => {
  const mock = createMockCtx()
  const instance = mountPlugin(
    mock.ctx,
    { autoExtractTools: false, prependDieToPath: false, registerSlashCommand: true },
    { toolsDir: 'C:\\nonexistent-dsh-re-skills-test' },
  )

  assert.deepEqual([...mock.skills.keys()], ['re-triage'])
  assert.equal(mock.skills.get('re-triage').invocation.modelInvocable, true)
  assert.equal(mock.skills.get('re-triage').invocation.userInvocable, true)
  assert.match(mock.skills.get('re-triage').content, /diec\.exe/)
  assert.deepEqual([...mock.commands.keys()], ['re'])

  const cmd = mock.commands.get('re')
  const statusRes = await cmd.handler({ rawInput: 'status' })
  assert.equal(statusRes.kind, 'success')
  const parsed = JSON.parse(statusRes.text)
  assert.equal(parsed.entrySkill, 're-triage')
  assert.equal(parsed.playbooks.length >= 6, true)
  assert.equal(parsed.flows.length, 10)

  const playbooksRes = await cmd.handler({ rawInput: 'playbooks' })
  assert.equal(playbooksRes.kind, 'success')
  assert.match(playbooksRes.text, /01-elang-and-domestic-auth\.md/)

  const flowsRes = await cmd.handler({ rawInput: 'flows' })
  assert.equal(flowsRes.kind, 'success')
  assert.match(flowsRes.text, /flow-01/)
  assert.match(flowsRes.text, /flow-10/)

  const badRes = await cmd.handler({ rawInput: 'unknown-cmd' })
  assert.equal(badRes.kind, 'error')

  await instance.dispose()
  assert.equal(mock.skills.size, 0)
  assert.equal(mock.commands.size, 0)
  assert.equal(mock.getDisposedCount(), 2)
})
