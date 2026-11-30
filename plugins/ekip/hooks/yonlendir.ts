import type { HttpInit } from 'claude-code'

export type Seviye = 'ekip-ust' | 'ekip-orta' | 'ekip-metin' | 'ekip-ceviri' | 'ekip-hafif' | 'ekip-yerel'
export type Ayarlar = {
  proxy?: { url: string; key: string }
  yerel?: { url: string }
  seviyeler?: Partial<Record<Seviye, string>>
}

const ISARET = /^Seviye: (ekip-(?:ust|orta|metin|ceviri|hafif|yerel))\s*$/m
const RED = "Bu makinede yerel model yok ya da kapalı; kişisel veri içeren işi Ocak'a verme."
const TTL = 60_000

// Yalnız system alanına bakılır; messages'a asla.
export function seviyeBul(system: unknown): Seviye | undefined {
  const metin = typeof system === 'string' ? system
    : Array.isArray(system) ? system.map((b) => (typeof b?.text === 'string' ? b.text : '')).join('\n') : ''
  return ISARET.exec(metin)?.[1] as Seviye | undefined
}

export async function ayarOku($: any): Promise<Ayarlar> {
  try {
    const j = JSON.parse(await $.fs.read(`${await $.env.get('HOME')}/.claude/ekip/ayarlar.json`))
    return j && typeof j === 'object' ? j : {}
  } catch { return {} }
}

const onbellek = new Map<string, { t: number; ids: string[] | null }>()
export const _onbellekSifirla = () => onbellek.clear()

export async function hedefHazir($: any, taban: string, model: string, key?: string): Promise<boolean> {
  let o = onbellek.get(taban)
  if (!o || Date.now() - o.t > TTL) {
    let ids: string[] | null = null
    try {
      const r = await $.http.fetch(taban + '/v1/models', key ? { headers: { 'x-api-key': key } } : undefined)
      if (r.ok) ids = (JSON.parse(r.text).data ?? []).map((m: any) => m.id)
    } catch { /* ulaşılamıyor: ids null kalır */ }
    o = { t: Date.now(), ids }
    onbellek.set(taban, o)
  }
  return !!o.ids?.includes(model)
}

export async function yonlendir($: any, e: { url: string; init?: HttpInit }, next: any): Promise<any> {
  if (next.origin.plugin !== 'engine' || !e.url.includes('/v1/messages')) return next(e)
  const govde = e.init?.body
  if (typeof govde !== 'string') return next(e)
  let j: any
  try { j = JSON.parse(govde) } catch { return next(e) }
  const seviye = seviyeBul(j?.system)
  if (!seviye) return next(e)

  const ayar = await ayarOku($)
  const yerel = seviye === 'ekip-yerel'
  const hedef = ayar.seviyeler?.[seviye] ?? ''
  const taban = yerel ? ayar.yerel?.url : ayar.proxy?.url
  const key = yerel ? undefined : ayar.proxy?.key
  if (!hedef || hedef.startsWith('claude') || !taban || (!yerel && !key)) return yerel ? { deny: RED } : next(e)

  // P0: aynı hook'ta next ikinci kez çağrılamaz; yedek kararı yönlendirmeden önce verilir.
  if (!(await hedefHazir($, taban, hedef, key))) {
    if (yerel) return { deny: RED }
    $.ui.status(`ekip: ${hedef} hazır değil, Claude yedeği`)
    return next(e)
  }

  const headers: Record<string, string> = {}
  for (const [k, v] of Object.entries(e.init?.headers ?? {})) {
    if (!['authorization', 'x-api-key', 'content-encoding'].includes(k.toLowerCase())) headers[k] = v
  }
  if (key) headers['x-api-key'] = key
  const u = new URL(e.url)
  $.ui.status(`ekip: ${seviye} → ${hedef}`)
  return next({ ...e, url: taban + u.pathname + u.search, init: { ...e.init, headers, body: JSON.stringify({ ...j, model: hedef }), compress: undefined } })
}
