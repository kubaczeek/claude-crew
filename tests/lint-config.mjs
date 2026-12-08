// Static checks of the crew config: frontmatter fields, cross-references and hook paths.
// `node tests/lint-config.mjs` (Node 18+, no dependencies).
import fs from 'node:fs'
import path from 'node:path'

const root = path.resolve(import.meta.dirname, '..')
const errors = []
const fm = (file) => {
  const m = fs.readFileSync(file, 'utf8').match(/^---\n([\s\S]*?)\n---\n/)
  if (!m) { errors.push(`${file}: no frontmatter`); return {} }
  const out = {}
  let key = null
  for (const line of m[1].split('\n')) {
    const kv = line.match(/^([A-Za-z-]+):\s*(.*)$/)
    if (kv) { key = kv[1]; out[key] = kv[2] }
    else if (key && /^\s+- /.test(line) && out[key] === '') out[key] = [line.replace(/^\s+- /, '').trim()]
    else if (key && /^\s+- /.test(line) && Array.isArray(out[key])) out[key].push(line.replace(/^\s+- /, '').trim())
  }
  return out
}

const skillsDir = path.join(root, '.claude/skills')
const skills = new Map(fs.readdirSync(skillsDir).map((d) => [d, fm(path.join(skillsDir, d, 'SKILL.md'))]))
for (const [dir, s] of skills) {
  if (s.name !== dir) errors.push(`skill ${dir}: name "${s.name}" must match its directory`)
  if (!s.description || s.description.length > 300) errors.push(`skill ${dir}: description missing or longer than 300 chars`)
  const body = fs.readFileSync(path.join(skillsDir, dir, 'SKILL.md'), 'utf8')
  for (const [, link] of body.matchAll(/\]\(([^)#:]+)\)/g)) if (!fs.existsSync(path.join(skillsDir, dir, link))) errors.push(`skill ${dir}: broken link ${link}`)
}

const agentsDir = path.join(root, '.claude/agents')
const KNOWN_TOOLS = new Set(['Read', 'Grep', 'Glob', 'Edit', 'Write', 'Bash', 'MultiEdit'])
for (const f of fs.readdirSync(agentsDir)) {
  const a = fm(path.join(agentsDir, f))
  const name = f.replace(/\.md$/, '')
  if (a.name !== name) errors.push(`agent ${f}: name must match file name`)
  if (!a.description) errors.push(`agent ${f}: description missing`)
  const tools = (a.tools ?? '').split(',').map((t) => t.trim()).filter(Boolean)
  if (!tools.length) errors.push(`agent ${f}: explicit tools list required (least privilege)`)
  for (const t of tools) if (!KNOWN_TOOLS.has(t)) errors.push(`agent ${f}: unknown tool ${t}`)
  if (tools.includes('Agent')) errors.push(`agent ${f}: subagents must not spawn subagents`)
  for (const s of [a.skills ?? []].flat()) {
    if (!skills.has(s)) errors.push(`agent ${f}: skill ${s} does not exist`)
    else if (skills.get(s)['disable-model-invocation'] === 'true') errors.push(`agent ${f}: skill ${s} has disable-model-invocation and cannot be preloaded`)
  }
  const writes = tools.some((t) => ['Edit', 'Write', 'MultiEdit'].includes(t))
  const scoped = /scope\.sh card/.test(fs.readFileSync(path.join(agentsDir, f), 'utf8'))
  if (writes && name !== 'builder' && !scoped) errors.push(`agent ${f}: write tools without the card scope hook`)
}

const ship = fs.readFileSync(path.join(skillsDir, 'ship/SKILL.md'), 'utf8')
for (const [, agent] of ship.matchAll(/the `([a-z-]+)` subagent/g)) if (!fs.existsSync(path.join(agentsDir, `${agent}.md`))) errors.push(`ship: unknown subagent ${agent}`)

for (const [, script] of ship.matchAll(/Bash\(bash ([^ )]+)/g)) {
  const p = path.join(root, script)
  if (!fs.existsSync(p)) errors.push(`ship: allowed-tools names a missing script ${script}`)
}
if (!/red\.sh/.test(ship)) errors.push('ship: the red check (red.sh) is not in the flow')

const settings = JSON.parse(fs.readFileSync(path.join(root, '.claude/settings.json'), 'utf8'))
const hookFiles = JSON.stringify(settings).match(/\.claude\/hooks\/[\w.-]+/g) ?? []
for (const h of hookFiles) {
  const p = path.join(root, h)
  if (!fs.existsSync(p)) errors.push(`settings: missing hook ${h}`)
  else if (!(fs.statSync(p).mode & 0o111)) errors.push(`settings: hook ${h} is not executable`)
}

if (errors.length) { console.error(errors.map((e) => `lint: ${e}`).join('\n')); process.exit(1) }
console.log(`lint: ${skills.size} skills, ${fs.readdirSync(agentsDir).length} agents, ${hookFiles.length} global hook(s): ok`)
