/**
 * dsh-re-skills/bundled-tools — zero-network local extraction & PATH wiring
 * for pre-packaged Windows x64 reverse-engineering tools (`vendor/win32-x64/`).
 *
 * Archives:
 * - die-bundle.tar.gz       -> <targetDir>/die/          (diec.exe, die.exe, Qt5 DLLs, signatures, YARA)
 * - wx-dbg-unicorn.tar.gz   -> <targetDir>/wx-dbg-tools/ (wx-unicorn.dp64, wx-dbg.sys, bp_console.exe, symbols)
 * - kernel-vendor.tar.gz    -> <targetDir>/kernel/       (EfiGuard, EfiDSEFix.exe, wanxu-x64mcp.dp64, scripts)
 * - scripts-bundle.tar.gz   -> <targetDir>/scripts/      (recon/*.ps1, android-lua/*.js|*.py)
 */

import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

import { debugLog, warnLog } from './log.js'

export const TOOLS_VERSION = '0.1.0'
export const READY_MARKER = '.ready'

export const TOOL_ARCHIVES = Object.freeze([
  { id: 'die', file: 'die-bundle.tar.gz', subdir: '', verifyRel: join('die', 'diec.exe') },
  { id: 'wx-dbg', file: 'wx-dbg-unicorn.tar.gz', subdir: 'wx-dbg-tools', verifyRel: join('wx-dbg', 'wx-dbg.sys') },
  { id: 'kernel', file: 'kernel-vendor.tar.gz', subdir: 'kernel', verifyRel: join('vendor', 'efiguard', 'EfiDSEFix.exe') },
  { id: 'scripts', file: 'scripts-bundle.tar.gz', subdir: 'scripts', verifyRel: join('android-lua', 'frida_dump_libengine_chunks.js') },
])

export function pluginRootDir() {
  return resolve(dirname(fileURLToPath(import.meta.url)), '..')
}

export function bundledVendorDir(root = pluginRootDir()) {
  return join(root, 'vendor', 'win32-x64')
}

export function defaultToolsDir() {
  return join(homedir(), '.dsh', 'dsh-re-skills', 'tools')
}

export function getToolPaths(targetDir = defaultToolsDir()) {
  const dieDir = join(targetDir, 'die')
  return {
    root: targetDir,
    dieDir,
    diecPath: join(dieDir, 'diec.exe'),
    dieGuiPath: join(dieDir, 'die.exe'),
    wxDbgToolsDir: join(targetDir, 'wx-dbg-tools'),
    wxDbgSysPath: join(targetDir, 'wx-dbg-tools', 'wx-dbg', 'wx-dbg.sys'),
    wxUnicornPlugin: join(targetDir, 'wx-dbg-tools', 'unicorn', 'wx-unicorn.dp64'),
    kernelDir: join(targetDir, 'kernel'),
    efiDseFixPath: join(targetDir, 'kernel', 'vendor', 'efiguard', 'EfiDSEFix.exe'),
    scriptsDir: join(targetDir, 'scripts'),
    reconScriptsDir: join(targetDir, 'scripts', 'recon'),
    androidLuaScriptsDir: join(targetDir, 'scripts', 'android-lua'),
  }
}

function normKey(p) {
  return String(p ?? '').replace(/\\/g, '/').replace(/\/+$/, '').toLowerCase()
}

export function prependDirToPath(dir, env = process.env) {
  if (!dir || !env) return false
  const targetKey = normKey(dir)
  const currentRaw = env.PATH ?? env.Path ?? ''
  const parts = currentRaw.split(';').map((s) => s.trim()).filter(Boolean)
  const filtered = parts.filter((p) => normKey(p) !== targetKey)
  if (parts.length > 0 && normKey(parts[0]) === targetKey && filtered.length === parts.length - 1) {
    return false
  }
  const next = [dir, ...filtered].join(';')
  env.PATH = next
  if ('Path' in env && env.Path !== env.PATH) {
    env.Path = next
  }
  return true
}

function defaultTarBinary(exists = existsSync) {
  const winTar = 'C:\\Windows\\System32\\tar.exe'
  try {
    if (exists(winTar)) return winTar
  } catch {
    // ignore
  }
  return 'tar'
}

export function ensureBundledTools({
  vendorDir = bundledVendorDir(),
  targetDir = defaultToolsDir(),
  version = TOOLS_VERSION,
  io = undefined,
} = {}) {
  const exists = io?.exists ?? existsSync
  const mkdir = io?.mkdir ?? ((p) => mkdirSync(p, { recursive: true }))
  const writeFile = io?.writeFile ?? ((p, content) => writeFileSync(p, content, 'utf8'))
  const runTar = io?.runTar ?? ((tarBin, args) => {
    const res = spawnSync(tarBin, args, {
      encoding: 'utf8',
      windowsHide: true,
      timeout: 180000,
    })
    return { status: res.status, stdout: res.stdout ?? '', stderr: res.stderr ?? '', error: res.error }
  })

  const tarBin = io?.tarBin ?? defaultTarBinary(exists)
  const results = {}
  let allOk = true

  for (const item of TOOL_ARCHIVES) {
    const destDir = item.subdir ? join(targetDir, item.subdir) : targetDir
    const markerDir = item.subdir ? destDir : join(targetDir, 'die')
    const marker = join(markerDir, READY_MARKER)
    const verifyPath = join(destDir, item.verifyRel)

    if (exists(marker) && exists(verifyPath)) {
      results[item.id] = { ok: true, extracted: false, path: verifyPath }
      continue
    }

    const archivePath = join(vendorDir, item.file)
    if (!exists(archivePath)) {
      allOk = false
      results[item.id] = { ok: false, extracted: false, reason: `archive missing: ${archivePath}` }
      warnLog(`bundled archive missing: ${archivePath}`)
      continue
    }

    try {
      mkdir(destDir)
    } catch (err) {
      allOk = false
      results[item.id] = { ok: false, extracted: false, reason: `mkdir failed: ${err?.message ?? err}` }
      continue
    }

    debugLog(`extracting ${item.file} -> ${destDir}`)
    const res = runTar(tarBin, ['-xzf', archivePath, '-C', destDir])
    if (res.error || res.status !== 0) {
      const detail = res.error?.message ?? (res.stderr || `exit ${res.status}`).trim()
      allOk = false
      results[item.id] = { ok: false, extracted: false, reason: `tar extract failed: ${detail}` }
      warnLog(`failed to extract ${item.file}: ${detail}`)
      continue
    }

    if (!exists(verifyPath)) {
      allOk = false
      results[item.id] = { ok: false, extracted: true, reason: `missing expected file after extract: ${verifyPath}` }
      warnLog(`expected file missing after extracting ${item.file}: ${verifyPath}`)
      continue
    }

    try {
      mkdir(markerDir)
      writeFile(marker, JSON.stringify({ id: item.id, version, file: item.file, extractedAt: Date.now() }) + '\n')
    } catch {
      // non-fatal; archive itself is extracted
    }

    results[item.id] = { ok: true, extracted: true, path: verifyPath }
  }

  return { ok: allOk, targetDir, paths: getToolPaths(targetDir), results }
}

export function runDieScan(filePath, { diecPath = getToolPaths().diecPath, timeoutMs = 30000 } = {}) {
  const target = String(filePath ?? '').trim()
  if (!target) return { ok: false, error: '用法：/re die <样本完整路径>' }
  if (!existsSync(diecPath)) return { ok: false, error: `diec.exe 未找到：${diecPath}` }
  if (!existsSync(target)) return { ok: false, error: `目标文件不存在：${target}` }

  const res = spawnSync(diecPath, ['-r', '-d', target], {
    encoding: 'utf8',
    windowsHide: true,
    timeout: timeoutMs,
  })
  if (res.error) return { ok: false, error: `diec 执行失败：${res.error.message}` }
  return {
    ok: res.status === 0,
    exitCode: res.status,
    stdout: (res.stdout ?? '').trim(),
    stderr: (res.stderr ?? '').trim(),
  }
}
