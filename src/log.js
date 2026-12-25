/**
 * dsh-re-skills/log — quiet-by-default logging.
 * Healthy lifecycle logs stay silent unless DSH_RE_SKILLS_DEBUG=1.
 */

export const TAG = '[dsh-re-skills]'

export function isDebugEnabled() {
  return process.env.DSH_RE_SKILLS_DEBUG === '1'
}

export function debugLog(...args) {
  if (isDebugEnabled()) {
    console.log(TAG, ...args)
  }
}

export function warnLog(...args) {
  console.warn(TAG, ...args)
}

export function errorLog(...args) {
  console.error(TAG, ...args)
}
