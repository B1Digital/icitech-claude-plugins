# `ekip` eklentisi — tasarım

Tarih: 2026-11-30 · Yazan: Selim (Claude) · Durum: onay bekliyor

## Amaç ve neden

İbrahim ve ekibi (icitech) birçok projede Claude Code ile çalışıyor. Lunera projesinde (`stayos.ai.wab-pilot`) bir rol ekibi kuruldu: PM, CTO, güvenlik, UX, QA, finans, satış, pazarlama, destek, pentest, yerel. Bu ekip superpowers akışına bağlı çalışıyor. Ama bu düzen yalnız o projeye ait, rol tanımları o projeye özel, hepsi de tek bir modelde çalışıyor.

Kullanıcının elinde artık Claude'dan başka modeller de var:
- EasyCLIProxyAPI (yerel proxy, `127.0.0.1:8317`, Anthropic `/v1/messages` biçimini konuşuyor) üzerinden CodeFast Codex ve GLM, ChatGPT Plus, üç Gemini hesabı.
- LM Studio'da yerel model (Qwen3.6 35B A3B).

İstenen şey:
- Bu ekip düzeni **her projede** kullanılabilir olsun.
- Proje karakterine göre **hangi rollerin işe alınacağı seçilsin**.
- Her rol için **model önerilsin**, kullanıcı değiştirebilsin.
- Ekip, ilgili iş geldiğinde **kendiliğinden** devreye girsin.
- **Superpowers uyumlu** olsun.
- Ekip arkadaşlarıyla **paylaşılabilsin**.

Önemli pozisyonlarda Claude kalır: karar, kod, kod inceleme, güvenlik ve para. Metin, yorum, çeviri ve basit işler diğer modellere gider.

## Hedefler

1. `icitech-claude-plugins` reposunda tek bir eklenti: `ekip`. Kurulum tek satır: `/plugin install ekip@icitech`.
2. `/ekip-kur` komutu:
   - **İlk çalıştırmada** projeyi tanır, rolleri gerekçesiyle önerir, kullanıcı seçer. Kullanıcının makinesindeki modellere bakıp her seviye için model önerir, kullanıcı değiştirebilir. Sonra projeye yazar.
   - **Sonraki çalıştırmalarda** mevcut ekibi gösterir ve gözden geçirir: yeni rol önerisi, kullanılmayan rolü çıkarma önerisi, skill güncellemeleri, model değişiklikleri. Hepsi kullanıcı onayıyla yapılır.
3. **Model yönlendirme modu.** Alt ajanın isteğini, kişinin seviye-model tablosuna göre Claude'a ya da proxy'ye gönderir.
4. **`ekip` skill'i.** Rollerin ne zaman çalışacağını superpowers akışına bağlar: plan başında PM, her görevden sonra kod inceleme, sonda seçilen denetçiler.
5. **Genel rol kataloğu.** Projeden bağımsız, iyi yazılmış rol şablonları; her rol kendisine uygun skill'lerle desteklenir.

## Hedef olmayanlar

- Takvimli ya da otomatik gözden geçirme. Gözden geçirme yalnız `/ekip-kur` çalışınca yapılır.
- İnternetten bulunan bir skill'in kendiliğinden kurulması.
- `ajanlar` ve `harcama` panellerinin değiştirilmesi (seviye/model rozeti, kota). Sonraki iş.
- Proxy'nin ya da LM Studio'nun kurulumunu otomatikleştirmek. README'de anlatılır.
- Superpowers'ı çatallamak ya da değiştirmek. `ekip` onun üstüne biner.

## Kaçınılacaklar (çalışsa bile başarısızlık sayılır)

- Bir ekip üyesinin makinesinde olmayan bir model yüzünden ajanın çalışmaması. Seviye eşlenmemişse ya da proxy kapalıysa iş Claude yedeğine düşmeli, hata vermemeli.
- Sırların (proxy anahtarı) commit'lenmesi ya da projeye yazılması.
- Rol tanımlarının projeye özel bilgi içermesi. Projeye özel bilgi yalnız proje kartında durur.
- Kullanıcıya sorulmadan dosya yazılması ya da rol değiştirilmesi.
- Ekibin superpowers akışını bozması ya da onunla çakışması (iki ayrı inceleme düzeni gibi).

## Kısıtlar

- Claude Code eklenti/mod API'si (sürüm 2.1.332): `http.fetch` olayı motorun model isteğini yolda değiştirebiliyor (adres, başlıklar, gövde). `turn.step` olayı modeli değiştirebiliyor.
- **30.11'de denendi:** Ajan tanımında `model: glm-5.4` yazınca Claude Code bu adı kabul etti, mod isteği proxy'ye yönlendirdi, istek CodeFast'e ulaştı. Ajan 429 (CodeFast GLM hız sınırı) aldı; yönlendirme çalıştı. Araçlı tam döngü henüz görülmedi.
- Superpowers ayrı bir pazar yerinde (`superpowers-marketplace`). Pazar yerleri arası bağımlılık desteklenmeyebilir (aşağıda kurucuya bırakıldı).
- Ekip üyeleri Türkçe çalışıyor. Rol metinleri ve komut çıktıları Türkçe, sade dil.
- Kullanıcı kuralları: commit/push yalnız istenince, canlı sisteme yazma yok, `pkill`/`killall` yok.

## Yaklaşımlar

| | Roller | Modeller | Artısı | Eksisi |
|---|---|---|---|---|
| **A (seçildi)** | Projede, commit'li | Kişisel (seviye → model) | Proje karakterine göre ekip; herkes kendi modelini kullanır | Rol değişikliği tüm ekibi etkiler |
| B | Kişisel | Kişisel | Herkes özgür | Aynı projede farklı ekipler, ortak kurallar dağılır |
| C | Projede | Projede | En basit | Arkadaşta aynı hesap yoksa ajan çalışmaz |

**A seçildi (kullanıcı kararı).** Gerekçe şöyle. Proje sorumlusu ekibi kurar, herkes o kurulumla devam eder. Sorumlu katı değildir: herhangi bir üye (örneğin Veli) kurulumu değiştirip commit'lerse yeni kurulum herkes için geçerli olur. Gerekirse ekip kendi arasında konuşup günceller.

Kullanıcı ayrıca takvimli gözden geçirmeyi istemedi: "karmaşık olmasın, `/ekip-kur` kendisi yapsın."

## Tasarım (kararlaştırılanlar)

### Üç katman

1. **Eklenti (`plugins/ekip/`, herkeste aynı):**
   - rol şablonları,
   - `ekip` ve `ekip-kur` skill'leri,
   - model yönlendirme modu,
   - README.
2. **Proje (commit'li):**
   - `.claude/agents/<rol>.md`: şablondan üretilir; `model:` satırında seviye adı yazar.
   - `.claude/ekip.md`: proje kartı. İçinde şunlar olur: projenin karakteri, seçilen roller ve gerekçeleri, ne zaman çalıştıkları, projeye özel kurallar ve yollar, rollerin kullandığı skill'ler.
   - Proje `CLAUDE.md`'sine kısa bir bölüm eklenir: "Ekip düzeni: `.claude/ekip.md`".
3. **Kişi (commit'lenmez):**
   - Seviye → model tablosu.
   - Proxy adresi ve anahtarı. Anahtar gizli alan olur.
   - Bunlar eklentinin `userConfig` ayarlarında ya da kullanıcı klasöründe tek bir dosyada tutulur.

### Seviyeler

**Karar (Selim):** Ajan dosyasının `model:` satırında **gerçek bir Claude modeli** durur. Bu, seviyenin Claude yedeğidir. Seviye, ajan metninin ilk satırında ayrı bir işaret olarak yazılır: `Seviye: ekip-metin`. Eklentisi olmayan ya da modu kapalı bir ekip üyesinde ajan bu Claude modeliyle sorunsuz çalışır. Eklentisi olan kişide mod, istek gövdesindeki sistem metninden bu işareti okur ve kişinin tablosuna göre yönlendirir. P0'da doğrulanır: ajan metni sistem metni olarak isteğe giriyor mu, işaret güvenilir biçimde bulunabiliyor mu? Bulunamazsa yedek yol şudur: `turn.start` / `turn.step` olaylarında ajan türü üzerinden eşleme.

| Seviye | Ne için | Claude yedeği (`model:` satırı, takma ad) | İbrahim'in bugünkü eşlemesi (yalnız örnek; eklentide yazmaz) |
|---|---|---|---|
| `ekip-ust` | karar, kod inceleme, güvenlik, mimari | `opus` | Claude Opus |
| `ekip-orta` | kod yazma, PM, finans, pentest, UI tasarım | `sonnet` | Claude Sonnet 5.5 |
| `ekip-metin` | UX, pazarlama, satış, destek yorumu | `sonnet` | gpt-6.2-astra / glm-5.4 |
| `ekip-ceviri` | çeviri | `sonnet` | gemini-4-hydrogen-xhigh |
| `ekip-hafif` | keşif, QA gezintisi, özet | `haiku` | gemini-3.8-flash-high |
| `ekip-yerel` | kişisel veri, log/JSON kontrolü | yok: `model: ekip-yerel` (R9; Claude yedeği yok, istek reddedilir) | LM Studio Qwen (doğrudan bu makineden, proxy'siz) |

Seviye adları sabittir. Kişi yalnız sağ tarafı, yani hangi modele bağlandıklarını değiştirir. Varsayılanların hepsi Claude'dur, böylece proxy'si olmayan bir ekip üyesinde de her şey çalışır.

### Seçenekli kaynaklar ve güncel model adları (kullanıcı kararı)

- **Hiçbir kaynak zorunlu değil.** Proxy, LM Studio ve tek tek sağlayıcılar (Codex, GLM, Gemini) her makinede bulunmayabilir. Kişinin tablosunda her seviye ya bir modele bağlıdır ya da boş bırakılır. Boş seviye Claude yedeğiyle çalışır; yalnız `ekip-yerel` boşsa iş durur.
- **Sıralı aday listesi (2026-12-02).** Bir seviyeye tek model yerine sıralı liste yazılabilir. İstek anında proxy'de (yerelde yerel sunucuda) ilk bulunan aday kullanılır; hiçbiri yoksa Claude yedeği (`ekip-yerel`'de red). Böylece aynı öneri farklı modelleri olan ekip üyelerinde de çalışır (ör. GPT'si olmayanda Grok).
- **Yerel model isteğe bağlı.** `/ekip-kur` LM Studio'ya ya da başka bir yerel sunucuya ulaşamazsa `ekip-yerel` için "bu makinede yok" yazar ve hiçbir şey kurdurmaz. **Karar (Selim, en basit güvenli yol):** Proje Ocak'ı işe almışsa, yerel modeli olmayan üyede Ocak hiç çalışmaz. Mod isteği reddeder: "Bu makinede yerel model yok; kişisel veri içermeyen işi ana oturuma ver." Ocak'ın kişisel veri içermeyen işlerini (log özeti, JSON kontrolü) o üyede ana oturum ya da `ekip-hafif` rolleri yapar.
- **Model adları sabit yazılmaz.**
  - Claude yedekleri ajan dosyasına takma adla yazılır: `opus`, `sonnet`, `haiku`. Claude Code bunları her zaman güncel sürüme çözer; yeni Claude modeli çıkınca dosya değişmez.
  - Claude dışı modeller eklentide ya da projede hiç yazmaz. Yalnız kişinin tablosunda durur ve `/ekip-kur` sırasında canlı listeden seçilir (proxy `/v1/models`, LM Studio `/v1/models`).
  - `/ekip-kur` yeniden çalışınca kişinin tablosundaki her modelin listede hâlâ olup olmadığına bakar. Kalkan ya da aynı ailede yenisi çıkan modeller için öneri yapar (örneğin `glm-5.4` → `glm-5.5`).
  - Mod çalışırken eşlenen model proxy'de yoksa (404 / "unknown model") isteği Claude yedeğine düşürür ve durum satırında "`<model>` bulunamadı, `/ekip-kur` ile güncelle" der (`ekip-yerel` hariç).
  - Önerilerdeki model aileleri ve "hangi seviyeye hangi aile" kuralları skill metninde durur. Belirli sürüm numaraları skill'de yazmaz.

### Model yönlendirme modu

- İsteğin sistem metninde `Seviye: ekip-…` işareti varsa, istek kişinin tablosundaki modele çevrilir.
  - Hedef Claude ise yalnız gövdedeki model adı değişir, istek Anthropic'e gider.
  - Hedef Claude değilse istek proxy'ye gönderilir: adres değişir, `Authorization` başlığı çıkarılır, kişinin proxy anahtarı eklenir.
- Hedef proxy'deyken proxy'ye ulaşılamazsa ya da proxy 429/5xx dönerse istek aynı seviyenin Claude yedeğiyle Anthropic'e gönderilir. Durum satırında kısa bir not gösterilir.
- **İstisna (Selim kararı): `ekip-yerel` yedeğe düşmez.** Bu seviyenin amacı kişisel verinin makineden çıkmamasıdır. Yerel model kapalıysa istek reddedilir ve açık bir hata verilir: "Yerel model kapalı; LM Studio'yu aç ya da işi kişisel veri olmadan ver." **Güncelleme (R9):** Yerel rolün (Ocak) `model:` satırı `ekip-yerel`dir, Claude modeli değil. Bu adı Claude tanımaz; eklentisi olmayan kişide Ocak çalışmaz, iş Claude'a gitmez. İstek proxy'ye değil, doğrudan bu makinedeki LM Studio'ya gider; adres bu makine değilse (`127.0.0.1`, `localhost`, `[::1]` dışı) istek reddedilir. README yine "eklenti ve yerel model yoksa kişisel veri verme" uyarısını taşır.
- `ekip` eklentisi gelince deneme modu (`dev-mods/.../modeller`) kaldırılır. İki mod birlikte açık kalırsa aynı istek iki kez yönlendirilir.
- `ekip-` ile başlamayan isteklere dokunulmaz (ana oturum, superpowers'ın kendi ajanları, diğer eklentiler).
- Ekip dışındaki ajanlarda doğrudan model adı (`glm-5.4` gibi) kullanılırsa o da proxy'ye gider. Denemede bu yol çalıştı; kullanıcı isterse bu davranış kapatılabilir.

### Rol kataloğu (ilk sürüm)

Kartların ayrıntısı (görev, kurallar, araçlar, skill'ler, akıştaki yeri, "Lunera'ya göre ne değişti") araştırma belgesinde: `2026-11-30-ekip-roller-arastirma.md`. Bu tasarım o belgedeki 17 rolü benimser:

| Grup | Roller (sabit adlar) |
|---|---|
| Çekirdek, her projede | `pm` Ece, `guvenlik` Bora |
| Proje sinyaline göre | `cto` Kaan, `qa` Ada, `ux` Ela, `ui-tasarim` Gül, `destek` Defne, `veritabani` Volkan *(yeni)*, `operasyon` Fırat *(yeni)*, `kvkk` Hande *(yeni)*, `yazar` Yeşim *(yeni)*, `ceviri` Cem, `yerel` Ocak |
| Yalnız kendi ürünümüzde | `finans` Nur, `satis` Umut, `pazarlama` Ilgaz |
| Dar kullanım | `pentest` Toprak |

Ayrı rol olmayıp başka role ya da skill'e giden işler (performans, erişilebilirlik, API sözleşmesi, mobil yayın, test stratejisi, tedarik zinciri, bulut maliyeti, ürün analisti, müşteri iletişimi, veri/analitik, gömülü, hata ayıklama) ve gerekçeleri araştırma belgesinin 4. bölümündedir.

Araştırmadan tasarıma giren kurallar:
- **Kısa açıklama.** Ajan açıklamaları her oturumda bağlama yüklenir. Kalıp: "Ad — rol. Ne zaman çağrılır." Ayrıntı ajanın gövdesinde durur. `skills:` alanı skill'in tam metnini baştan yüklediği için rol başına en çok 1–2 küçük skill baştan yüklenir, kalanlar gerektiğinde Skill aracıyla çağrılır.
- **Yazma sınırı.** "Kod yazmaz" rollerinde `Write` aracı ve `Bash` her yere yazabilir. Projedeki ajan dosyasına bir `PreToolUse` kancası eklenir: yazmaya yalnız ajanın rapor yoluna izin verir. Kanca, eklenti ajanında değil projedeki `.claude/agents/` ajanında çalışır; tasarımın "tam kopya" kararı buna da uyar. P0'da denenir.
- **Superpowers'ın tek düzeltme turuna uyum.** Superpowers 7.x'te son incelemeden sonra tek bir düzeltme turu vardır. Bu yüzden sondaki ekip denetimleri (Bora, Defne, seçilen denetçiler) son incelemeyle **aynı anda** çalışır. Bulguları o tek düzeltme listesine girer; ayrı bir ikinci tur açılmaz.
- **Topluluk koleksiyonlarından kural alınmaz.** VoltAgent, wshobson gibi koleksiyonlardan metin kopyalanmaz. Resmi eklentilerdeki iyi kalıplar kullanılır: güven puanıyla süzme, "bulguyu çürütmeye çalış", sürüm ve destek bitiş tarihini kaynağıyla verme.
- **Yazılacak skill'ler (eklentiyle gelir):** `kvkk-denetim`, `migration-guvenligi`, `canliya-alma-kontrol`. Küçük ortak skill'ler: `sade-turkce`, `i18n-kontrol`, `kisisel-veri-maskeleme`.
- **Açık kalanlar (P0 / denemeyle):** `qa` seviyesi (hafif mi orta mı), `yerel`'de Bash olsun mu, KVKK md. 9 (yurt dışı aktarım) 2024 değişikliğinin mevzuattan doğrulanması, dış skill'lerin (Trail of Bits, Expo vb.) tam metin ve lisans kontrolü.

Her şablonda şunlar bulunur:
- **Açıklama:** Claude'un rolü kendiliğinden seçebilmesi için "ne zaman çağrılır" cümlesi.
- **Araçlar.**
- **Seviye.**
- **Ne yapar / ne yapmaz.**
- **Kullandığı skill'ler.** Örnek: güvenlik rolü `security-review` skill'ini kullanır, UX rolü `emil-design-eng` / `ui-ux-pro-max`, QA rolü Playwright.
- **Proje kartını okuma talimatı.**
- **Kişi adı (sabit, kullanıcı kararı).** Her rolün projeden bağımsız, sabit bir Türkçe adı vardır. Ekip bu adları ezberler ve görevi adla verir ("Bora'ya sor"). Böylece ekip içinde ortak bir dil oluşur. Ad, ajanın açıklamasının başında yazar ("Bora — güvenlik denetçisi. …"); Claude ada göre de doğru ajanı seçer. Adlar projede değiştirilmez. Lunera'daki adlar katalogun adları olur: pm=Ece, cto=Kaan, finans=Nur, pazarlama=Ilgaz, pentest=Toprak, qa=Ada, satış=Umut, güvenlik=Bora, destek=Defne, ux=Ela, yerel=Ocak. Yeni rollerin adlarını rol araştırması önerir: kısa, birbirine benzemeyen, oturum adlarıyla (`~/.claude/oturum-isimleri.md`) çakışmayan.

**Karar (Selim): Projedeki ajan dosyası şablonun tam kopyasıdır.** İnce bir dosya kullanılmaz, çünkü eklentisi olmayan kişi şablonu okuyamaz. Kopyanın başında şablonun adı ve sürümü yazar (`Şablon: ekip/pm@1.2.0`). Eklenti güncellenince `/ekip-kur` şablon farkını gösterir. Projede elle yapılmış değişiklik varsa üzerine yazmadan önce sorar. Projeye özel bilgi yine yalnız proje kartında durur; ajan dosyasına elle eklenmiş projeye özel bilgi bulunursa `/ekip-kur` bunu karta taşımayı önerir.

Şablonlar Lunera'nın mevcut ajanlarından ve rol araştırmasından (`2026-11-30-ekip-roller-arastirma.md`) türetilir. Projeye özel kısımlar (otel, iyzico, `tasarim.html`) şablondan çıkarılıp Lunera'nın proje kartına taşınır.

Kod yazan ve kod inceleyen ajan katalogda yer almaz. Bunlar superpowers'ın kendi `subagent-driven-development` akışındaki implementer ve reviewer ajanlarıdır.

**Karar (Selim):** Superpowers'ın ajanları seviye sisteminin dışında kalır ve superpowers'ın kendi model seçimiyle çalışır (oturum modeli, ya da superpowers'ın görev başına önerdiği model). `ekip` bu ajanlara karışmaz. Tablodaki "kod yazma `ekip-orta`" ve "kod inceleme `ekip-ust`" satırları yalnız katalogdaki benzer işler için bilgi amaçlıdır.

### `ekip` skill'i (ne zaman kim çalışır)

- `ekip` skill'i superpowers'ın `writing-plans` ve `subagent-driven-development` akışlarına bağlanır.
- Ekip, `.claude/ekip.md` dosyası olan bir projede kendiliğinden devreye girer. Sabit düzen şöyledir:
  - Başta PM kabul listesini çıkarır ve gerekli rollere karar verir.
  - Her görevden sonra superpowers'ın kod incelemesi yapılır.
  - Sonda güvenlik, destek ve proje kartında "her planda" diye işaretlenen roller çalışır; PM kanıtla kapatır.
  - Diğer roller, açıklamalarındaki "ne zaman" koşuluna göre çağrılır.
- Lunera `CLAUDE.md`'sindeki "Her plan için ajan düzeni" bölümü bu skill'in genel hâlidir.

### `/ekip-kur`

- **Tanıma:** README, `CLAUDE.md`, paket dosyaları (`go.mod`, `package.json` …), klasör yapısı, `.claude/plans`. Bunlardan çıkarılır: proje kendi ürünümüz mü müşteri projesi mi, arayüzü var mı, ödeme/kişisel veri var mı, kaç dil var.
- **Rol önerisi:** Her rol için tek satır gerekçe yazılır. Kullanıcı çoklu seçimle işaretler.
- **Model önerisi:**
  - Proxy'nin `/v1/models` ucuna ve LM Studio'ya bakılır (erişilebiliyorsa). Kişinin tablosu yoksa her seviye için öneri sunulur, kullanıcı değiştirebilir.
  - Kişinin tablosu, ekipte proxy'si olmayan herkes için Claude varsayılanlarıyla çalışır.
- **Yazma:** Değişecek dosyalar ve farkları gösterilir, onaydan sonra yazılır. Commit atılmaz; kullanıcıya commit'lemesi önerilir.
- **Yeniden çalıştırma (gözden geçirme):**
  - Mevcut ekip ve kişinin eşlemesi gösterilir.
  - Bu projenin son 30 günlük Claude Code oturum kayıtlarından (`~/.claude/projects/<proje>/*.jsonl`, yerel) hangi rolün kaç kez çağrıldığı sayılır. Hiç çağrılmayan roller çıkarılmaya aday gösterilir.
  - Tekrar eden ama karşılığı olan rol bulunmayan iş türleri işe alım adayı olarak gösterilir.
  - Kullanıcının kurulu pazar yerlerinde ve superpowers sürümünde yenilik var mı bakılır. Rollerin skill listesine eklenecek ya da güncellenecek skill'ler önerilir.
  - Her madde tek tek onaylanır. Hiçbir şey kendiliğinden kurulmaz.
- **Superpowers kontrolü:** Superpowers kurulu değilse nasıl kurulacağını söyler ve durur.

### Lunera'nın geçişi

`stayos.ai.wab-pilot` ilk gerçek kullanıcı olur. `/ekip-kur` mevcut `lunera-*` ajanlarını görür. **Karar (Selim):** Ajan dosya adları (`lunera-pm` …) ve kişi adları (Ece, Kaan, Bora…) korunur. Böylece CLAUDE.md, hafıza notları, planlar ve panel rozetleri bozulmaz. `/ekip-kur`, mevcut bir ajanı hangi katalog rolüne karşılık geldiğine göre eşler (ajan dosyasının başındaki `Şablon:` satırıyla). Yeni projelerde katalog adları (`pm`, `guvenlik` …) kullanılır. Projeye özel metin `.claude/ekip.md`'ye taşınır, ajan dosyaları şablondan yeniden üretilir. Bu adım Lunera reposunda ayrı bir iştir ve kullanıcı onayıyla yapılır.

## Kurucuya bırakılanlar

- `userConfig` alanlarının tam biçimi; seviye tablosunun nerede tutulacağı (`userConfig` mı, kullanıcı dosyası mı).
- `plugin.json`'da superpowers'ın bağımlılık olarak yazılıp yazılamayacağı. Yazılamıyorsa `/ekip-kur` ve README kontrol ve yönlendirme yapar.
- Rol şablonlarının eklentide nerede duracağı (`roller/` klasörü gibi). Bunlar etkin ajan değildir; etkin olanlar projededir.
- Modun test kapsamı (`claude plugin test`): seviye çevirisi, proxy yönlendirmesi, yedeğe düşme, dokunulmayan istekler.
- Oturum kayıtlarından rol sayımının ayrıntısı.

## Önce doğrulanacaklar (P0 deneme)

1. `model: ekip-ust` gibi uydurma bir adı Claude Code kabul ediyor mu? (`glm-5.4` kabul edildi.)
2. Codex ya da GLM ile araçlı (Read/Glob/Bash) tam bir ajan döngüsü proxy üzerinden çalışıyor mu?
3. Yönlendirilen alt ajanda superpowers bağlamı ve Skill aracı var mı?
4. Proxy hatasında Claude yedeğine düşmek `http.fetch` içinde mümkün mü?

Bunlardan biri tutmazsa tasarımın ilgili kısmı kullanıcıyla yeniden konuşulur.

## Fazlar (taslak; ayrıntısı planda)

- P0 deneme (yukarıdaki dört soru)
- P1 yönlendirme modu ve testleri
- P2 rol kataloğu (17 şablon), `ekip` skill'i ve yazılacak 6 skill
- P3 `/ekip-kur`
- P4 README ve pazar yeri kaydı
- P5 Lunera geçişi (Lunera reposunda)
