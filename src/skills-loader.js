/**
 * dsh-re-skills/skills-loader — loads the single model-invocable entry skill
 * (`re-triage`) and appends resolved local tool paths without modifying IG5.
 */

import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

import { pluginRootDir } from './bundled-tools.js'

export const ENTRY_SKILL_NAME = 're-triage'

export function parseSkillMarkdown(text, nameHint = ENTRY_SKILL_NAME) {
  const match = /^---\r?\n([\s\S]*?)\r?\n---\r?\n([\s\S]+)$/.exec(text)
  if (!match) {
    throw new Error(`Skill ${nameHint} requires YAML frontmatter and markdown body`)
  }
  const fields = {}
  for (const line of match[1].split(/\r?\n/)) {
    const field = /^(name|description):\s*(.+)$/.exec(line)
    if (!field) continue
    const raw = field[2].trim()
    fields[field[1]] = raw.startsWith('"') ? JSON.parse(raw) : raw
  }
  if (fields.name !== nameHint || !fields.description?.trim()) {
    throw new Error(`Invalid skill metadata for ${nameHint}`)
  }
  return { name: fields.name, description: fields.description.trim(), body: match[2].trim() }
}

export function formatRuntimeToolsAppendix(toolPaths) {
  if (!toolPaths?.root) return ''
  return [
    '',
    '---',
    '',
    '## 4. 本机随包工具路径（启动时自动注入）',
    `- DIE 命令行查壳：\`${toolPaths.diecPath}\`（GUI：\`${toolPaths.dieGuiPath}\`）`,
    `- wx-dbg / wx-unicorn：\`${toolPaths.wxDbgToolsDir}\`（\`wx-unicorn.dp64\` / \`wx-dbg.sys\`）`,
    `- 内核底座（EfiGuard / 调试器插件）：\`${toolPaths.kernelDir}\``,
    `- 侦察与 Android Lua Frida 脚本：\`${toolPaths.scriptsDir}\`（\`recon/\` 与 \`android-lua/\`）`,
  ].join('\n')
}

export function loadEntrySkill({ root = pluginRootDir(), toolPaths = undefined } = {}) {
  const directory = join(root, 'skills', ENTRY_SKILL_NAME)
  const file = join(directory, 'SKILL.md')
  const raw = readFileSync(file, 'utf8')
  const { name, description, body } = parseSkillMarkdown(raw, ENTRY_SKILL_NAME)

  return {
    name,
    description,
    source: 'bundled',
    path: file,
    resourceBase: { kind: 'directory', path: directory },
    invocation: { modelInvocable: true, userInvocable: true },
    content: body + formatRuntimeToolsAppendix(toolPaths),
  }
}

export function listPlaybooks(root = pluginRootDir()) {
  const dir = join(root, 'skills', ENTRY_SKILL_NAME, 'playbooks')
  if (!existsSync(dir)) return []
  return readdirSync(dir).filter((f) => f.endsWith('.md')).sort()
}

export function listFlows(root = pluginRootDir()) {
  const dir = join(root, 'skills', ENTRY_SKILL_NAME, 'flows')
  if (!existsSync(dir)) return []
  return readdirSync(dir, { withFileTypes: true })
    .filter((d) => d.isDirectory())
    .map((d) => d.name)
    .sort()
}
