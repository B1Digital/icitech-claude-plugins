import type { HttpInit } from 'claude-code'
import type { Seviye, Son } from '../types'

export type { Seviye }
export type Ayarlar = {
  proxy?: { url: string; key: string }
  yerel?: { url: string }
  // Tek model ya da sıralı aday listesi: proxy'de ilk bulunan seçilir.
  seviyeler?: Partial<Record<Seviye, string | string[]>>
}

const ISARET = /^Seviye: (ekip-(?:ust|orta|metin|ceviri|hafif|yerel))\s*$/m
const RED = "Bu makinede yerel model yok ya da kapalı; kişisel veri içeren işi Ocak'a verme."
const TTL = 60_000
const SON = { plugin: 'ekip', key: 'son' } as const
// Tek kural (ekip-kur.py ve ajanlar paneliyle aynı): adında claude geçen ya da Claude takma adı olan model Claude'dur.
export const claudeMu = (m: string) => /claude/i.test(m) || /^(opus|sonnet|haiku)$/i.test(m)
// Yerel istek kişisel veri taşır; yalnız bu makinedeki sunucuya gidebilir.
const buMakine = (u: string) => { try { return ['127.0.0.1', 'localhost', '[::1]', '::1'].includes(new URL(u).hostname) } catch { return false } }

// Panel (ajanlar) gerçek modeli buradan okur; yazılamazsa yönlendirme yine sürer.
async function bildir($: any, seviye: Seviye, model: string, yol: Son['yol']) {
  try { await $.state.set(SON, { seviye, model, yol, zaman: Date.now() }) } catch {}
}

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

// Aynı taban için tek istek: sürerken gelenler aynı Promise'i bekler.
const onbellek = new Map<string, { t: number; ids: Promise<string[] | null> }>()
export const _onbellekSifirla = () => onbellek.clear()

export async function hedefHazir($: any, taban: string, model: string, key?: string): Promise<boolean> {
  let o = onbellek.get(taban)
  if (!o || Date.now() - o.t > TTL) {
    const ids = (async () => {
      try {
        const r = await $.http.fetch(taban + '/v1/models', key ? { headers: { 'x-api-key': key } } : undefined)
        return r.ok ? ((JSON.parse(r.text).data ?? []).map((m: any) => m.id) as string[]) : null
      } catch { return null } // ulaşılamıyor
    })()
    o = { t: Date.now(), ids }
    onbellek.set(taban, o)
  }
  return !!(await o.ids)?.includes(model)
}

// İstek gövdesinden seviye; ayrıştırılamazsa undefined. İşaret düşse de (ör. bağlam sıkıştırması) model: ekip-yerel yerel sayılır.
export function seviyeOku(e: { init?: HttpInit }): Seviye | undefined {
  try {
    if (typeof e.init?.body !== 'string') return undefined
    const j = JSON.parse(e.init.body)
    return seviyeBul(j?.system) ?? (j?.model === 'ekip-yerel' ? 'ekip-yerel' : undefined)
  } catch { return undefined }
}

const mesajMi = (e: { url: string }, next: any) => next.origin.plugin === 'engine' && e.url.includes('/v1/messages')

// Kanca düşerse ya da atarsa kişisel veri Claude'a gitmesin: yerel istek, next çağrılmadıysa reddedilir; çağrıldıysa (istek yerel modele gitti) sonucu tekrar verilir.
export function yakala(_$: any, e: { url: string; init?: HttpInit }, next: any): any {
  return !next.called && mesajMi(e, next) && seviyeOku(e) === 'ekip-yerel' ? { deny: RED } : next(e)
}

export async function yonlendir($: any, e: { url: string; init?: HttpInit }, next: any): Promise<any> {
  const seviye = mesajMi(e, next) ? seviyeOku(e) : undefined
  if (!seviye) return next(e)
  if (seviye !== 'ekip-yerel') return yonlendirSeviye($, e, next, seviye)
  // next çağrıldıysa istisna yukarı atılır: .catch(yakala) sonucu tekrar verir, ikinci istek gitmez.
  let cagrildi = false
  const n: any = (x: any) => { cagrildi = true; return next(x) }
  n.origin = next.origin
  try { return await yonlendirSeviye($, e, n, seviye) } catch (err) { if (cagrildi) throw err; return { deny: RED } }
}

async function yonlendirSeviye($: any, e: { url: string; init?: HttpInit }, next: any, seviye: Seviye): Promise<any> {
  const j = JSON.parse(e.init!.body as string)
  const ayar = await ayarOku($)
  const yerel = seviye === 'ekip-yerel'
  const eslenen = ayar.seviyeler?.[seviye]
  const adaylar = (Array.isArray(eslenen) ? eslenen : [eslenen]).filter((m): m is string => typeof m === 'string' && !!m && !claudeMu(m))
  const taban = (yerel ? ayar.yerel?.url : ayar.proxy?.url)?.replace(/\/+$/, '')
  const key = yerel ? undefined : ayar.proxy?.key
  // Eşleme boş ya da Claude (claudeMu): istek bilerek Claude'a gider, yedek sayılmaz, ekip.son yazılmaz (yerelde red yazılır).
  if (!adaylar.length) return yerel ? (await bildir($, seviye, typeof eslenen === 'string' ? eslenen : '', 'red'), { deny: RED }) : next(e)
  // P0: aynı hook'ta next ikinci kez çağrılamaz; yedek kararı yönlendirmeden önce verilir. Liste önbellekte, adaylar tek istekle sınanır.
  let hedef: string | undefined
  if (taban && (!yerel || buMakine(taban)) && (yerel || key)) {
    for (const m of adaylar) if (await hedefHazir($, taban, m, key)) { hedef = m; break }
  }
  if (!hedef) {
    if (yerel) { await bildir($, seviye, adaylar[0]!, 'red'); return { deny: RED } }
    await bildir($, seviye, String(j.model ?? ''), 'claude-yedek')
    $.ui.status(`ekip: ${adaylar.join(', ')} hazır değil, Claude yedeği`)
    return next(e)
  }

  const headers: Record<string, string> = {}
  for (const [k, v] of Object.entries(e.init?.headers ?? {})) {
    if (!['authorization', 'x-api-key', 'content-encoding'].includes(k.toLowerCase())) headers[k] = v
  }
  if (key) headers['x-api-key'] = key
  const u = new URL(e.url)
  await bildir($, seviye, hedef, yerel ? 'yerel' : 'proxy')
  $.ui.status(`ekip: ${seviye} → ${hedef}`)
  return next({ ...e, url: taban + u.pathname + u.search, init: { ...e.init, headers, body: JSON.stringify({ ...j, model: hedef }), compress: undefined } })
}
