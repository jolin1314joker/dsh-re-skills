/**
 * dsh-re-skills — IG5-complementary reverse-engineering triage skill,
 * two-tier battle playbooks/case library, and bundled tool extractor for DSH.
 *
 * Strictly zero-intrusion: never modifies, replaces, or disables IG5 tools,
 * skills, or system prompts. Only registers the single model-invocable entry
 * skill `re-triage` and an optional read-only `/re` slash command.
 */

import { existsSync } from 'node:fs'

import {
  bundledVendorDir,
  defaultToolsDir,
  ensureBundledTools,
  getToolPaths,
  pluginRootDir,
  prependDirToPath,
  runDieScan,
} from './bundled-tools.js'
import { debugLog, warnLog } from './log.js'
import { loadSchemastery } from './schemastery.js'
import { listFlows, listPlaybooks, loadEntrySkill } from './skills-loader.js'

export const name = 'dsh-re-skills'

export function createPluginConfig(z) {
  return z.object({
    autoExtractTools: z.boolean().default(true),
    prependDieToPath: z.boolean().default(true),
    registerSlashCommand: z.boolean().default(true),
  })
}

const schema = await loadSchemastery()
export const Config = schema.z ? createPluginConfig(schema.z) : undefined

function readField(cfg, key, fallback) {
  const val = cfg?.[key]
  if (val && typeof val.get === 'function') return val.get()
  return val === undefined ? fallback : val
}

function unquotePath(input) {
  const v = String(input ?? '').trim()
  if (!v) return ''
  if ((v[0] === '"' || v[0] === "'") && v.at(-1) === v[0] && v.length >= 3) {
    return v.slice(1, -1)
  }
  return v
}

function buildSlashCommand({ root, toolsState, getPaths }) {
  return {
    name: 're',
    description: '逆向技能与知识库：查看随包工具状态、用 DIE 查壳、列出实战速查卡与槽位手册。',
    input: { hint: 'status | die <path> | playbooks | flows' },
    async handler(invocation) {
      const raw = String(invocation?.rawInput ?? '').trim()
      const match = /^(\S+)?(?:\s+([\s\S]*))?$/.exec(raw)
      const action = (match?.[1] || 'status').toLowerCase()
      const arg = unquotePath(match?.[2] || '')

      if (action === 'status') {
        const paths = getPaths()
        const payload = {
          plugin: name,
          entrySkill: 're-triage',
          platform: process.platform,
          toolsReady: toolsState.ok,
          toolsRoot: paths.root,
          diecExists: existsSync(paths.diecPath),
          wxDbgExists: existsSync(paths.wxDbgSysPath),
          efiDseFixExists: existsSync(paths.efiDseFixPath),
          androidLuaScriptsExists: existsSync(paths.androidLuaScriptsDir),
          playbooks: listPlaybooks(root),
          flows: listFlows(root),
        }
        return { kind: 'success', text: JSON.stringify(payload, null, 2) }
      }

      if (action === 'playbooks') {
        return { kind: 'success', text: listPlaybooks(root).join('\n') || '(none)' }
      }

      if (action === 'flows') {
        return { kind: 'success', text: listFlows(root).join('\n') || '(none)' }
      }

      if (action === 'die') {
        const scan = runDieScan(arg, { diecPath: getPaths().diecPath })
        if (!scan.ok) {
          return { kind: 'error', text: scan.error || scan.stderr || `diec exit ${scan.exitCode}` }
        }
        return { kind: 'success', text: scan.stdout || '(no output)' }
      }

      return { kind: 'error', text: '用法：/re status | die <样本完整路径> | playbooks | flows' }
    },
  }
}

export function mountPlugin(ctx, config = {}, options = {}) {
  const root = options.root ?? pluginRootDir()
  const targetDir = options.toolsDir ?? defaultToolsDir()
  const vendorDir = options.vendorDir ?? bundledVendorDir(root)

  const autoExtractTools = readField(config, 'autoExtractTools', true)
  const prependDieToPath = readField(config, 'prependDieToPath', true)
  const registerSlashCommand = readField(config, 'registerSlashCommand', true)

  let toolsState = { ok: false, targetDir, paths: getToolPaths(targetDir), results: {} }
  if (process.platform === 'win32' && autoExtractTools) {
    toolsState = ensureBundledTools({ vendorDir, targetDir })
    if (!toolsState.ok) {
      warnLog('some bundled tools failed to extract; inspect DSH_RE_SKILLS_DEBUG=1 for details')
    }
    if (prependDieToPath && existsSync(toolsState.paths.dieDir)) {
      prependDirToPath(toolsState.paths.dieDir)
      debugLog(`prepended ${toolsState.paths.dieDir} to PATH`)
    }
  } else {
    debugLog(`skipping bundled tool extraction (platform=${process.platform}, autoExtractTools=${autoExtractTools})`)
  }

  const skill = loadEntrySkill({ root, toolPaths: toolsState.paths })
  const command = buildSlashCommand({ root, toolsState, getPaths: () => toolsState.paths })
  const fibers = []
  let disposed = false

  if (typeof ctx?.inject === 'function') {
    fibers.push(ctx.inject(['skills'], (scope) => {
      if (disposed) return
      const service = scope.get('skills')
      const remove = service.register(skill)
      const cleanup = () => { if (typeof remove === 'function') remove() }
      if (typeof scope.effect === 'function') {
        scope.effect(() => cleanup)
        return
      }
      return cleanup
    }))

    if (registerSlashCommand) {
      fibers.push(ctx.inject(['commands'], (scope) => {
        if (disposed) return
        const service = scope.get('commands')
        const remove = service.register(command)
        const cleanup = () => { if (typeof remove === 'function') remove() }
        if (typeof scope.effect === 'function') {
          scope.effect(() => cleanup)
          return
        }
        return cleanup
      }))
    }
  }

  const dispose = async () => {
    if (disposed) return
    disposed = true
    await Promise.all(fibers.map((f) => (typeof f?.dispose === 'function' ? f.dispose() : undefined)))
  }

  if (typeof ctx?.effect === 'function') {
    ctx.effect(() => () => dispose())
  }

  return { skill, command, toolsState, dispose }
}

/**
 * Cordis plugin entrypoint — MUST return `undefined` (never a plain object),
 * otherwise Cordis throws `TypeError: Invalid effect`.
 */
export function apply(ctx, config = {}) {
  mountPlugin(ctx, config)
}
