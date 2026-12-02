import { expect, test } from 'claude-code/testing'

const PANE = {
  plugin: 'ajanlar',
  component: 'Pane',
  requestId: 'agents',
  props: {
    title: 'Ajanlar',
    isFocused: false,
    bodyColumns: 60,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 40 },
    view: {},
  },
} as const

test('an implementer run shows live, then ends with its result', async ($, on) => {
  // These hooks stand for the engine beneath the plugin.
  on('command.register', () => ({ value: { command: 'ajanlar' } }))
  on('ui.panes', () => ({ value: [] }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('clock.every', () => ({ value: null }))
  on('agent.list', () => ({ value: [] }))
  on('store.get', () => ({ value: undefined }))
  on('store.set', () => ({ value: undefined }))
  // LiteLLM list says $8 in / $40 out for opus-5-5 here, so the estimate must come from the list, not the table.
  on('http.fetch', () => ({ value: { status: 200, ok: true, headers: {}, text: JSON.stringify({ 'claude-opus-5-5': { input_cost_per_token: 8e-6, output_cost_per_token: 4e-5, cache_read_input_token_cost: 4e-7, cache_creation_input_token_cost: 1e-5 } }) } }))
  on('session.usage', () => ({ value: { startedAt: 0, context: {}, rateLimits: [], cost: { usd: 1.5 } } }))
  on('agent.spawn', () => ({ model: 'claude-opus-5-5', agentId: 'a1' }))
  on('tool.call', () => ({ result: {} }))
  on('turn.complete', (_, e) => ({ text: e.answer }))
  on('turn.step', async function* (_, e) {
    return { turnId: e.turnId, index: e.index, answer: '', toolUses: [], stopReason: 'end_turn', usage: { model: 'claude-opus-5-5', input_tokens: 1000, output_tokens: 300, cache_read_input_tokens: 200, cache_creation_input_tokens: 0 } }
  })

  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.agent.spawn({ prompt: 'p', description: 'Implement Task 2: token cache', subagentType: 'general-purpose' })
  // One opus-5-5 request at list prices: (1000·8 + 200·0.4 + 300·40) / 1e6 = $0.02008
  for await (const _ of $.turn.step({ turnId: 't1', index: 0, model: 'claude-opus-5-5', messageCount: 1, agentId: 'a1' })) { /* drain */ }
  await $.tool.call({ tool: 'Edit', file_path: '/x/IciSignalNotificationService.cs', old_string: 'a', new_string: 'b', agentId: 'a1' })

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect((await ui.find({ type: 'Text', text: /^ÇALIŞIYOR$/ })) != null).toBe(true)
    expect((await ui.find({ type: 'Text', text: / KODLA  #2 token cache/ })) != null).toBe(true)
    expect((await ui.find({ type: 'Text', text: /Edit IciSignalNotificationService\.cs/ })) != null).toBe(true)
    expect((await ui.find({ type: 'Text', text: /↑1\.2k ↓300 ~\$0\.02/ })) != null).toBe(true)
    await ui.unmount()
  }

  await $.turn.complete({ answer: '\n### **DONE**: 3 tests `green`', durationMs: 1000, isAborted: false, turnId: 't1', agentId: 'a1', reason: 'answer' })

  const ui = await $.ui.mount({ ...PANE, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^ÇALIŞIYOR$/ })) == null).toBe(true)
  expect((await ui.find({ type: 'Text', text: /^BİTENLER$/ })) != null).toBe(true)
  expect((await ui.find({ type: 'Text', text: /DONE: 3 tests green/ })) != null).toBe(true)
  await ui.unmount()
})

test('a denied spawn is listed as failed with the reason', async ($, on) => {
  on('ui.panes', () => ({ value: [] }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('agent.spawn', () => ({ deny: 'policy says no' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: {}, rateLimits: [], cost: { usd: 0 } } }))

  await $.agent.spawn({ prompt: 'p', description: 'Spec review Task 1', subagentType: 'general-purpose' })

  const ui = await $.ui.mount({ ...PANE, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /✖  SPEC  #1/ })) != null).toBe(true)
  expect((await ui.find({ type: 'Text', text: /policy says no/ })) != null).toBe(true)
  await ui.unmount()
})

test('the main session card and a workflow block show live', async ($, on) => {
  on('command.register', () => ({ value: { command: 'ajanlar' } }))
  on('clock.every', () => ({ value: null }))
  on('agent.list', () => ({ value: [] }))
  on('store.get', () => ({ value: undefined }))
  on('http.fetch', () => ({ value: { status: 500, ok: false, headers: {}, text: '' } }))
  on('session.usage', () => ({ value: { startedAt: 0, context: {}, rateLimits: [], cost: { usd: 2 } } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('tool.call', () => ({ result: {} }))

  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.turn.start({ text: 'hi', turnId: 't0' })
  await $.tool.call({ tool: 'Read', file_path: '/repo/Program.cs' })
  await $.tool.call({
    tool: 'Workflow',
    script: "export const meta = {\n  name: 'review-changes',\n  description: 'x',\n  phases: [{ title: 'Review' }, { title: 'Verify' }],\n}\nawait agent('a')",
  })

  const ui = await $.ui.mount({ ...PANE, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: / ANA OTURUM  çalışıyor/ })) != null ? 'ok' : 'missing / ANA OTURUM  çalışıyor/').toBe('ok')
  expect((await ui.find({ type: 'Text', text: /Workflow review-changes/ })) != null ? 'ok' : 'missing /Workflow review-changes/').toBe('ok')
  expect((await ui.find({ type: 'Text', text: / WORKFLOW  review-changes/ })) != null ? 'ok' : 'missing / WORKFLOW  review-changes/').toBe('ok')
  expect((await ui.find({ type: 'Text', text: /aşamalar: Review → Verify/ })) != null ? 'ok' : 'missing /aşamalar: Review → Verify/').toBe('ok')
  await ui.unmount()
})

// Ekip rol ajanı: proje ajan dosyası ve ekip modunun son yönlendirme kararı.
const GUVENLIK = '---\nname: guvenlik\ndescription: "Bora — güvenlik denetçisi. Kimlik ve yetki."\ntools: Read\n---\nSeviye: ekip-ust\nŞablon: ekip/guvenlik@0.1.0\n\nSen Bora.'
function ekipOrtami(on: any, o: { son?: unknown; ayar?: string; dosyaYok?: boolean } = {}) {
  on('ui.panes', () => ({ value: [] }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.usage', () => ({ value: { startedAt: 0, context: {}, rateLimits: [], cost: { usd: 0 } } }))
  on('session.cwd', () => ({ value: '/proje' }))
  on('env.get', () => ({ value: '/home/t' }))
  on('fs.read', (_: any, e: any) => {
    if (e.path === '/proje/.claude/agents/guvenlik.md' && !o.dosyaYok) return { value: GUVENLIK }
    if (e.path === '/home/t/.claude/ekip/ayarlar.json' && o.ayar) return { value: o.ayar }
    throw new Error('ENOENT')
  })
  on('state.get', (_: any, e: any, next: any) =>
    e.plugin === 'ekip' ? { value: { value: o.son, version: o.son ? 1 : 0 } } : next(e))
  on('agent.spawn', () => ({ model: 'claude-sonnet-5-5', agentId: 'g1' }))
  on('turn.step', async function* (_: any, e: any) {
    return { turnId: e.turnId, index: e.index, answer: '', toolUses: [], stopReason: 'end_turn', usage: { model: 'claude-sonnet-5-5', input_tokens: 1000, output_tokens: 300, cache_read_input_tokens: 0, cache_creation_input_tokens: 0 } }
  })
}
const kart = async ($: any) => {
  await $.agent.spawn({ prompt: 'p', description: 'Güvenlik denetimi', subagentType: 'guvenlik' })
  for await (const _ of $.turn.step({ turnId: 't1', index: 0, model: 'claude-sonnet-5-5', messageCount: 1, agentId: 'g1' })) { /* drain */ }
  return $.ui.mount({ ...PANE, surface: 'terminal' })
}
const var_ = async (ui: any, re: RegExp) => ((await ui.find({ type: 'Text', text: re })) != null ? 'var' : `yok ${re}`)

test('(a) ekip ajan kartında ad ve seviye görünür', async ($, on) => {
  ekipOrtami(on)
  const ui = await kart($)
  expect(await var_(ui, /Bora · guvenlik · ekip-ust/)).toBe('var')
  await ui.unmount()
})

test('(b) ekip.son proxy ise gerçek model görünür, dolar yok', async ($, on) => {
  ekipOrtami(on, { son: { seviye: 'ekip-ust', model: 'glm-5.4', yol: 'proxy', zaman: Date.now() + 60_000 } })
  const ui = await kart($)
  expect(await var_(ui, /ekip-ust → glm-5\.4/)).toBe('var')
  // The card's spend line counts requests, no dollar estimate (the footer's session total is not the card's).
  expect((await ui.find({ type: 'Text', text: /↑1\.0k ↓300 · 1 istek/ }))?.text.includes('$')).toBe(false)
  await ui.unmount()
})

test('(b2) ekip.son yoksa ayarlar eşlemesi "(eşleme)" notuyla', async ($, on) => {
  ekipOrtami(on, { ayar: JSON.stringify({ proxy: { url: 'u', key: 'gizli' }, seviyeler: { 'ekip-ust': 'gemini-3-pro' } }) })
  const ui = await kart($)
  expect(await var_(ui, /ekip-ust → gemini-3-pro \(eşleme\)/)).toBe('var')
  expect(await var_(ui, /gizli/)).toBe('yok /gizli/')
  await ui.unmount()
})

test('(b3) eşleme aday listesiyse ilk aday "(eşleme)" notuyla', async ($, on) => {
  ekipOrtami(on, { ayar: JSON.stringify({ seviyeler: { 'ekip-ust': ['opus', 3, 'gpt-6', 'grok-4.7'] } }) })
  const ui = await kart($)
  expect(await var_(ui, /ekip-ust → gpt-6 \(eşleme\)/)).toBe('var')
  await ui.unmount()
})

test('(c) ekip yoksa kart değişmez', async ($, on) => {
  ekipOrtami(on, { dosyaYok: true })
  const ui = await kart($)
  expect(await var_(ui, /guvenlik · sonnet-5-5 · 0 araç/)).toBe('var')
  expect(await var_(ui, /~<\$0\.01/)).toBe('var')
  expect(await var_(ui, /Bora|ekip-/)).toBe('yok /Bora|ekip-/')
  await ui.unmount()
})

test('(d) başka seviyenin kararı varken eşlenen kota modeli dolarla sayılmaz', async ($, on) => {
  ekipOrtami(on, {
    son: { seviye: 'ekip-orta', model: 'glm-5.4', yol: 'proxy', zaman: Date.now() + 60_000 },
    ayar: JSON.stringify({ seviyeler: { 'ekip-ust': 'gemini-3-pro' } }),
  })
  const ui = await kart($)
  expect(await var_(ui, /ekip-ust → gemini-3-pro \(eşleme\)/)).toBe('var')
  expect((await ui.find({ type: 'Text', text: /↑1\.0k ↓300/ }))?.text.split('│ ')[1]).toBe('↑1.0k ↓300 · 1 istek')
  await ui.unmount()
})

test('(e) eşleme Claude takma adıysa (opus) dolarla sayılır', async ($, on) => {
  ekipOrtami(on, { ayar: JSON.stringify({ seviyeler: { 'ekip-ust': 'opus' } }) })
  const ui = await kart($)
  expect(await var_(ui, /ekip-ust → opus \(eşleme\)/)).toBe('var')
  expect((await ui.find({ type: 'Text', text: /↑1\.0k ↓300/ }))?.text.includes('$')).toBe(true)
  await ui.unmount()
})
