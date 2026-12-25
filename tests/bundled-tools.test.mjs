import test from 'node:test'
import assert from 'node:assert/strict'
import { existsSync, mkdtempSync, rmSync, statSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

import {
  TOOL_ARCHIVES,
  bundledVendorDir,
  ensureBundledTools,
  prependDirToPath,
} from '../src/bundled-tools.js'

test('all 4 vendor archives exist and are under 50 MB each', () => {
  const vendorDir = bundledVendorDir()
  for (const item of TOOL_ARCHIVES) {
    const p = join(vendorDir, item.file)
    assert.equal(existsSync(p), true, `Missing archive: ${p}`)
    const mb = statSync(p).size / (1024 * 1024)
    assert.equal(mb < 50, true, `Archive exceeds 50 MB: ${p} (${mb.toFixed(2)} MB)`)
  }
})

test('ensureBundledTools extracts all archives cleanly and is idempotent on second run', () => {
  const tempRoot = mkdtempSync(join(tmpdir(), 'dsh-re-skills-test-'))
  try {
    const first = ensureBundledTools({ targetDir: tempRoot })
    assert.equal(first.ok, true, JSON.stringify(first.results))
    assert.equal(existsSync(first.paths.diecPath), true)
    assert.equal(existsSync(join(first.paths.dieDir, 'Qt5Core.dll')), true)
    assert.equal(existsSync(first.paths.wxDbgSysPath), true)
    assert.equal(existsSync(first.paths.wxUnicornPlugin), true)
    assert.equal(existsSync(first.paths.efiDseFixPath), true)
    assert.equal(existsSync(join(first.paths.androidLuaScriptsDir, 'frida_dump_libengine_chunks.js')), true)

    for (const item of TOOL_ARCHIVES) {
      assert.equal(first.results[item.id].extracted, true)
    }

    const second = ensureBundledTools({ targetDir: tempRoot })
    assert.equal(second.ok, true)
    for (const item of TOOL_ARCHIVES) {
      assert.equal(second.results[item.id].extracted, false)
    }
  } finally {
    rmSync(tempRoot, { recursive: true, force: true })
  }
})

test('prependDirToPath prepends once without duplicating case-insensitive entries', () => {
  const env = { PATH: 'C:\\Windows\\System32;c:\\tools\\die' }
  assert.equal(prependDirToPath('C:\\Tools\\DIE', env), true)
  assert.equal(env.PATH, 'C:\\Tools\\DIE;C:\\Windows\\System32')
  assert.equal(prependDirToPath('C:\\Tools\\DIE', env), false)
})
