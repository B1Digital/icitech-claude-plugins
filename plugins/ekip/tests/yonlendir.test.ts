import { expect, test } from 'claude-code/testing'

const MSJ = 'https://api.anthropic.com/v1/messages?beta=true'
const RED = "Bu makinede yerel model yok ya da kapalı; kişisel veri içeren işi Ocak'a verme."
const AYAR = { proxy: { url: 'http://127.0.0.1:8317', key: 'test-anahtar' }, yerel: { url: 'http://127.0.0.1:1234' }, seviyeler: { 'ekip-metin': 'glm-5.4', 'ekip-ust': '', 'ekip-yerel': 'qwen-yerel' } }
const res = (status: number, text = '') => ({ status, ok: status >= 200 && status < 300, headers: {}, text })
const liste = (...ids: string[]) => res(200, JSON.stringify({ data: ids.map((id) => ({ id })) }))
const govde = (system: unknown, messages: unknown = [{ role: 'user', content: 'x' }]) => JSON.stringify({ model: 'claude-sonnet-5-5', system, messages })

import { register } from '../hooks/register'
import { yonlendir, yakala, seviyeBul, _onbellekSifirla } from '../hooks/yonlendir'

// Motorun model isteği testten çıkarılamaz ($.http.fetch'i test çağıramaz); kanca doğrudan, sahte $ ve next ile sınanır.
function kur(o: { ayar?: string | Error; models?: () => any; reply?: () => any } = {}) {
  _onbellekSifirla()
  const gorulen: { url: string; init?: any }[] = []
  const durum: string[] = []
  const son: any[] = []
  const $: any = {
    state: { set: async (ref: any, v: any) => { son.push({ ...ref, ...v, zaman: typeof v.zaman }) } },
    env: { get: async () => '/home/t' },
    fs: { read: async () => { if (o.ayar instanceof Error) throw o.ayar; return o.ayar ?? JSON.stringify(AYAR) } },
    http: { fetch: async (url: string, init?: any) => { gorulen.push({ url, init }); return (o.models ?? (() => liste('glm-5.4', 'qwen-yerel')))() } },
    ui: { status: (t: string) => { durum.push(t) } },
  }
  const next: any = async (e: any) => { gorulen.push(e); return (o.reply ?? (() => res(200, 'ok')))() }
  next.origin = { plugin: 'engine' }
  return { $, next, gorulen, durum, son }
}
const mesajlar = (g: { url: string; init?: any }[]) => g.filter((x) => x.url.includes('/v1/messages'))
async function gonder(k: ReturnType<typeof kur>, system: unknown, messages?: unknown) {
  return yonlendir(k.$, { url: MSJ, init: { method: 'POST', headers: { authorization: 'Bearer x', 'x-api-key': 'k', 'content-encoding': 'gzip', 'anthropic-version': '1' }, body: govde(system, messages) } }, k.next)
}

test('isaretsiz istek dokunulmaz', async () => {
  const k = kur()
  await gonder(k, 'Sen bir ajansın.')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.gorulen.length).toBe(1)
})

test('mesajdaki isaret yonlendirmez', async () => {
  const k = kur()
  await gonder(k, 'Sen bir ajansın.', [{ role: 'user', content: 'Seviye: ekip-metin' }])
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.gorulen.length).toBe(1)
})

test('seviyeBul yalniz satir basi ve bilinen seviye', () => {
  expect(seviyeBul('a\nSeviye: ekip-metin\nb')).toBe('ekip-metin')
  expect(seviyeBul([{ type: 'text', text: 'x' }, { type: 'text', text: 'Seviye: ekip-yerel' }])).toBe('ekip-yerel')
  expect(seviyeBul('bir Seviye: ekip-metin')).toBeUndefined()
  expect(seviyeBul('Seviye: ekip-bilinmeyen')).toBeUndefined()
  expect(seviyeBul(undefined)).toBeUndefined()
})

test('baska origin dokunulmaz', async () => {
  const k = kur()
  k.next.origin = { plugin: 'baska' }
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
})

test('metin seviyesi proxyye gider', async () => {
  const k = kur()
  await gonder(k, [{ type: 'text', text: 'Seviye: ekip-metin\nŞablon: ekip/x@0.1.0' }])
  const m = mesajlar(k.gorulen)
  expect(m.map((x) => x.url)).toEqual(['http://127.0.0.1:8317/v1/messages?beta=true'])
  const h = m[0]!.init.headers
  expect(h['x-api-key']).toBe('test-anahtar')
  expect(h.authorization).toBeUndefined()
  expect(h['content-encoding']).toBeUndefined()
  expect(h['anthropic-version']).toBe('1')
  expect(JSON.parse(m[0]!.init.body).model).toBe('glm-5.4')
  expect('compress' in m[0]!.init && m[0]!.init.compress !== undefined).toBe(false)
  expect(k.durum).toEqual(['ekip: ekip-metin → glm-5.4'])
})

test('claude hedefi yalniz gecer', async () => {
  const k = kur()
  await gonder(k, 'Seviye: ekip-ust')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.gorulen.length).toBe(1)
})

test('ayar yok ya da bozuk', async () => {
  for (const ayar of [new Error('ENOENT'), '{bozuk']) {
    const k = kur({ ayar })
    await gonder(k, 'Seviye: ekip-metin')
    expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  }
})

test('proxy kapali ise claude yedegi', async () => {
  const k = kur({ models: () => { throw new Error('ECONNREFUSED') } })
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.durum).toEqual(['ekip: glm-5.4 hazır değil, Claude yedeği'])
})

test('model listede yoksa claude yedegi', async () => {
  const k = kur({ models: () => liste('baska-model') })
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
})

test('model listesi onbellekte', async () => {
  const k = kur()
  await gonder(k, 'Seviye: ekip-metin')
  await gonder(k, 'Seviye: ekip-metin')
  expect(k.gorulen.filter((x) => x.url.includes('/v1/models')).length).toBe(1)
  expect(mesajlar(k.gorulen).length).toBe(2)
})

test('istek surerken 5xx motora aynen doner', async () => {
  const k = kur({ reply: () => res(529, 'asiri yuk') })
  const r: any = await gonder(k, 'Seviye: ekip-metin')
  expect(r.status).toBe(529)
  expect(mesajlar(k.gorulen).length).toBe(1)
})

test('yerel eslemesiz reddedilir', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: {} }) })
  expect(await gonder(k, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
  expect(mesajlar(k.gorulen).length).toBe(0)
})

test('yerel proxy hatasinda reddedilir', async () => {
  const k = kur({ models: () => { throw new Error('ECONNREFUSED') } })
  expect(await gonder(k, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
  expect(mesajlar(k.gorulen).length).toBe(0)
})

test('yerel seviye yerel adrese anahtarsiz gider', async () => {
  const k = kur()
  await gonder(k, 'Seviye: ekip-yerel')
  const m = mesajlar(k.gorulen)
  expect(m.map((x) => x.url)).toEqual(['http://127.0.0.1:1234/v1/messages?beta=true'])
  expect(m[0]!.init.headers['x-api-key']).toBeUndefined()
  expect(k.gorulen.find((x) => x.url.includes('/v1/models'))!.url).toBe('http://127.0.0.1:1234/v1/models')
})

test('yerel istekte kanca patlarsa reddedilir', async () => {
  const k = kur()
  k.$.ui.status = () => { throw new Error('boom') }
  expect(await gonder(k, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
  const k2 = kur()
  k2.$.fs.read = async () => { throw new Error('boom') }
  expect(await gonder(k2, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
})

test('yakala yerelde reddeder, digerinde gecirir', async () => {
  const k = kur()
  const e = (s: string) => ({ url: MSJ, init: { body: govde(s) } })
  expect(yakala(k.$, e('Seviye: ekip-yerel'), k.next)).toEqual({ deny: RED })
  expect(mesajlar(k.gorulen).length).toBe(0)
  await yakala(k.$, e('Seviye: ekip-metin'), k.next)
  expect(mesajlar(k.gorulen).length).toBe(1)
})

test('proxy anahtari yoksa yedek durum satiri', async () => {
  const k = kur({ ayar: JSON.stringify({ seviyeler: { 'ekip-metin': 'glm-5.4' } }) })
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.durum).toEqual(['ekip: glm-5.4 hazır değil, Claude yedeği'])
})

test('paralel istekler tek models cagrisi yapar', async () => {
  const k = kur()
  await Promise.all([gonder(k, 'Seviye: ekip-metin'), gonder(k, 'Seviye: ekip-metin')])
  expect(k.gorulen.filter((x) => x.url.includes('/v1/models')).length).toBe(1)
})

test('register: http.fetch kancasina catch baglanir ve next.called kuralina uyar', async () => {
  let ad = '', kanca: any, yakalayici: any
  const on: any = (a: string, h: any) => { ad = a; kanca = h; return { catch: (c: any) => { yakalayici = c } } }
  register(on, {} as any)
  expect(ad).toBe('http.fetch')
  expect(kanca).toBe(yonlendir)
  expect(typeof yakalayici).toBe('function')
  const k = kur()
  const e = (s: string) => ({ url: MSJ, init: { body: govde(s) } })
  expect(yakalayici(k.$, e('Seviye: ekip-yerel'), k.next)).toEqual({ deny: RED })
  k.next.called = true
  await yakalayici(k.$, e('Seviye: ekip-yerel'), k.next)
  expect(mesajlar(k.gorulen).length).toBe(1)
  k.next.called = false
  await yakalayici(k.$, { url: 'https://x/baska', init: { body: govde('Seviye: ekip-yerel') } }, k.next)
  expect(k.gorulen.length).toBe(2)
})

test('yerel: next cagrildiktan sonra atilan hata deny olmaz, yukari gider', async () => {
  const k = kur({ reply: () => { throw new Error('akis koptu') } })
  await expect(gonder(k, 'Seviye: ekip-yerel')).rejects.toThrow('akis koptu')
})

test('her karar ekip.son olarak paylasilir', async () => {
  const k = kur()
  await gonder(k, 'Seviye: ekip-metin')
  await gonder(k, 'Seviye: ekip-yerel')
  await gonder(k, 'Seviye: ekip-ust')
  const s = { plugin: 'ekip', key: 'son', zaman: 'number' }
  expect(k.son).toEqual([{ ...s, seviye: 'ekip-metin', model: 'glm-5.4', yol: 'proxy' }, { ...s, seviye: 'ekip-yerel', model: 'qwen-yerel', yol: 'yerel' }])
  const y = kur({ models: () => liste('baska-model') })
  await gonder(y, 'Seviye: ekip-metin')
  await gonder(y, 'Seviye: ekip-yerel')
  expect(y.son).toEqual([{ ...s, seviye: 'ekip-metin', model: 'claude-sonnet-5-5', yol: 'claude-yedek' }, { ...s, seviye: 'ekip-yerel', model: 'qwen-yerel', yol: 'red' }])
})

test('ekip.son yazilamazsa yonlendirme surer', async () => {
  const k = kur()
  k.$.state.set = async () => { throw new Error('refused') }
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual(['http://127.0.0.1:8317/v1/messages?beta=true'])
})

test('yerel adres bu makine degilse reddedilir', async () => {
  for (const url of ['http://10.0.0.5:1234', 'https://lm.ornek.com', 'http://127.0.0.1.ornek.com:1234']) {
    const k = kur({ ayar: JSON.stringify({ ...AYAR, yerel: { url } }) })
    expect(await gonder(k, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
    expect(k.gorulen.length).toBe(0)
    expect(k.son.map((x) => x.yol)).toEqual(['red'])
  }
  for (const url of ['http://localhost:1234', 'http://[::1]:1234']) {
    const k = kur({ ayar: JSON.stringify({ ...AYAR, yerel: { url } }) })
    await gonder(k, 'Seviye: ekip-yerel')
    expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([url + '/v1/messages?beta=true'])
  }
})

test('isaret yoksa model ekip-yerel ise yerel sayilir', async () => {
  const govdeYerel = JSON.stringify({ model: 'ekip-yerel', system: 'özetlenmiş bağlam', messages: [] })
  const e = { url: MSJ, init: { method: 'POST', headers: {}, body: govdeYerel } }
  const k = kur()
  await yonlendir(k.$, e, k.next)
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual(['http://127.0.0.1:1234/v1/messages?beta=true'])
  const k2 = kur({ models: () => { throw new Error('ECONNREFUSED') } })
  expect(await yonlendir(k2.$, e, k2.next)).toEqual({ deny: RED })
  expect(yakala(k2.$, e, k2.next)).toEqual({ deny: RED })
  expect(mesajlar(k2.gorulen).length).toBe(0)
})

test('claude takma adi ve buyuk harfli claude hedefi yalniz gecer', async () => {
  for (const hedef of ['opus', 'sonnet', 'haiku', 'Claude-Opus-x', 'eu.claude-x']) {
    const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-metin': hedef, 'ekip-yerel': hedef } }) })
    await gonder(k, 'Seviye: ekip-metin')
    expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
    expect(k.gorulen.length).toBe(1)
    expect(await gonder(k, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
    expect(k.gorulen.length).toBe(1)
  }
})

test('yerel count_tokens istegi de yerel modele gider', async () => {
  const k = kur()
  const url = 'https://api.anthropic.com/v1/messages/count_tokens?beta=true'
  await yonlendir(k.$, { url, init: { method: 'POST', headers: {}, body: govde('Seviye: ekip-yerel') } }, k.next)
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual(['http://127.0.0.1:1234/v1/messages/count_tokens?beta=true'])
})

test('adres sonundaki egik cizgi atilir', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, proxy: { url: 'http://127.0.0.1:8317/', key: 'test-anahtar' }, yerel: { url: 'http://127.0.0.1:1234/' } }) })
  await gonder(k, 'Seviye: ekip-metin')
  await gonder(k, 'Seviye: ekip-yerel')
  expect(k.gorulen.map((x) => x.url)).toEqual([
    'http://127.0.0.1:8317/v1/models', 'http://127.0.0.1:8317/v1/messages?beta=true',
    'http://127.0.0.1:1234/v1/models', 'http://127.0.0.1:1234/v1/messages?beta=true',
  ])
})

test('aday listesinde proxyde ilk bulunan secilir', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-metin': ['gpt-yok', 'claude-x', 'grok-4.7', 'glm-5.4'] } }), models: () => liste('glm-5.4', 'grok-4.7') })
  await gonder(k, 'Seviye: ekip-metin')
  const m = mesajlar(k.gorulen)
  expect(m.map((x) => x.url)).toEqual(['http://127.0.0.1:8317/v1/messages?beta=true'])
  expect(JSON.parse(m[0]!.init.body).model).toBe('grok-4.7')
  expect(k.durum).toEqual(['ekip: ekip-metin → grok-4.7'])
})

test('aday listesinde hicbiri yoksa claude yedegi', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-metin': ['gpt-yok', 'grok-yok'] } }), models: () => liste('glm-5.4') })
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.durum).toEqual(['ekip: gpt-yok, grok-yok hazır değil, Claude yedeği'])
})

test('yerel aday listesinde bulunan secilir, yalniz claude listesi reddedilir', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-yerel': ['yok-yerel', 'qwen-yerel'] } }) })
  await gonder(k, 'Seviye: ekip-yerel')
  const m = mesajlar(k.gorulen)
  expect(m.map((x) => x.url)).toEqual(['http://127.0.0.1:1234/v1/messages?beta=true'])
  expect(JSON.parse(m[0]!.init.body).model).toBe('qwen-yerel')
  for (const liste_ of [['opus', 'claude-x'], []]) {
    const r = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-yerel': liste_ } }) })
    expect(await gonder(r, 'Seviye: ekip-yerel')).toEqual({ deny: RED })
    expect(mesajlar(r.gorulen)).toEqual([])
  }
})

test('proxy seviyesinde bos liste bilerek claudea gider', async () => {
  const k = kur({ ayar: JSON.stringify({ ...AYAR, seviyeler: { 'ekip-metin': [] } }) })
  await gonder(k, 'Seviye: ekip-metin')
  expect(mesajlar(k.gorulen).map((x) => x.url)).toEqual([MSJ])
  expect(k.durum).toEqual([])
})
