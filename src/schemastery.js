/**
 * dsh-re-skills/schemastery — optional loader for `@deepseek-ai/schemastery`.
 */

import { createRequire } from 'node:module'
import { pathToFileURL } from 'node:url'

import { debugLog } from './log.js'

export const SCHEMASTERY_PEER = '@deepseek-ai/schemastery'

function resolveFrom(base, specifier) {
  try {
    return createRequire(base).resolve(specifier)
  } catch {
    return ''
  }
}

function unwrapSchemaModule(mod) {
  if (!mod) return undefined
  if (typeof mod.object === 'function' && typeof mod.boolean === 'function') return mod
  if (mod.default && typeof mod.default.object === 'function' && typeof mod.default.boolean === 'function') {
    return mod.default
  }
  return undefined
}

export async function loadSchemastery({ baseUrl = import.meta.url, importFn = (u) => import(u) } = {}) {
  const ownPath = resolveFrom(baseUrl, SCHEMASTERY_PEER)
  if (!ownPath) return { z: undefined, source: '' }
  try {
    const mod = await importFn(pathToFileURL(ownPath).href)
    const z = unwrapSchemaModule(mod)
    if (z) {
      debugLog(`schemastery resolved from ${ownPath}`)
      return { z, source: ownPath }
    }
  } catch {
    // ignore in bare environments
  }
  return { z: undefined, source: '' }
}
