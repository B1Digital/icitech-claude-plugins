# ekip

Projeye bir rol ajanı ekibi kurar: PM, CTO, güvenlik, UX, QA, finans ve diğerleri. Her rolün sabit bir adı vardır (Ece, Kaan, Bora…). Rol, superpowers akışında doğru anda çalışır: planın başında ve sonunda, kod incelemesinde, canlıya almadan önce.

Eklenti iki iş yapar:

- **Kurar.** `/ekip-kur` projeye rol ajanlarını (`.claude/agents/`) ve ekip kartını (`.claude/ekip.md`) yazar. Hiçbir dosyayı göstermeden ve sormadan yazmaz.
- **Yönlendirir.** Her rolün bir seviyesi vardır. Kişi isterse bir seviyeyi başka bir modele (proxy ya da yerel model) bağlar. Ayar yoksa ya da model kapalıysa iş Claude ile devam eder.

## Kurulum

Önce superpowers (ekip onun akışının üstüne kurulur):

```
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
```

Sonra ekip:

```
/plugin marketplace add B1Digital/icitech-claude-plugins
/plugin install ekip@icitech
```

## İsteğe bağlı: başka modeller

Hiçbiri şart değil. Hiçbirini kurmazsan bütün roller Claude ile çalışır.

- **Proxy** (ör. EasyCLIProxyAPI): Claude dışındaki modelleri (GPT, GLM, Gemini, Grok) tek adresten verir. `/ekip-kur` çalışan proxy'yi kendisi bulur.
- **Yerel model** (ör. LM Studio): Ocak için. Kişisel veri makineden çıkmaz. Modeli **en az 32K bağlamla** yükle. Sunucu Anthropic biçimini (`/v1/messages`) konuşmalı ve bu makinede olmalı (`127.0.0.1` ya da `localhost`); başka adres reddedilir.

## /ekip-kur

Projede `/ekip-kur` yaz. Sırayla:

1. Superpowers kurulu mu diye bakar. Yoksa durur ve ne yapacağını söyler.
2. Projeyi tanır (dil, ürün türü, ödeme, kişisel veri) ve her rol için tek satır gerekçeyle öneri yapar.
3. Proxy ve yerel modeli arar, her seviye için bir model önerir. Sen onaylarsın.
4. Dosyaları yazar. Her değişikliği önce farkıyla gösterir. Projede zaten `lunera-pm` gibi ajanlar varsa adlarını korur.

Proje kuruluysa `/ekip-kur` gözden geçirme yapar: hangi rol hiç çağrılmadı, hangisi eksik, şablon eskidi mi, model listeden kalktı mı.

## Ekip

| Ad | Rol | İşi |
|---|---|---|
| Ece | `pm` | Plan başında kabul ölçütlerini çıkarır ve rolleri seçer; sonda her ölçütü kanıtla kapatır |
| Kaan | `cto` | Kütüphane, mimari, altyapı ve sürüm kararı verir; bedelini yazar |
| Bora | `guvenlik` | Kimlik, yetki, sır, dosya yükleme ve ödemeyi saldırgan gözüyle okur |
| Toprak | `pentest` | Çalışan önizleme kopyasında açıkları gerçek isteklerle doğrular |
| Ela | `ux` | Ekranı teknik olmayan kullanıcı gözüyle ve erişilebilirlik açısından denetler |
| Gül | `ui-tasarim` | Yeni ekranın düzenini kodlamadan önce önerir |
| Ada | `qa` | Test planı çıkarır, çalışan uygulamayı gezip kırık ve eksikleri listeler |
| Nur | `finans` | Ücretli çağrı, maliyet, fiyat ve ödemede para kaybı arar |
| Umut | `satis` | Paket, fiyat, deneme ve satın alma akışında satışı engelleyenleri söyler |
| Ilgaz | `pazarlama` | Konumlandırma, landing metni ve marka dilini denetler |
| Defne | `destek` | Kullanıcının desteğe sormadan ilerleyebildiğine bakar: ipucu, boş durum, hata metni |
| Cem | `ceviri` | Dil dosyası, arayüz ve landing metni çevirir |
| Ocak | `yerel` | Kişisel veri içeren basit işleri yerel modelle yapar (log özeti, biçim kontrolü) |
| Volkan | `veritabani` | Migration ve şema değişikliğinin canlı veriyi kaybetmeden uygulanıp uygulanamayacağına bakar |
| Fırat | `operasyon` | Dockerfile, CI, sürüm ve mağaza yayınında güvenli canlıya alma ve geri dönüşü denetler |
| Hande | `kvkk` | Kişisel veri toplama, saklama, yurt dışına gönderme ve silmeyi denetler (hukuki görüş değildir) |
| Yeşim | `yazar` | Teslim dokümanı, README, runbook ve API belgesini koda göre yazar ve doğrular |

Hepsi kod yazmaz, commit atmaz. Bulguları kodlayan ajan düzeltir. Projeye hangi rollerin gireceğini `/ekip-kur` önerir.

## Seviyeler

Her rol bir seviyeye bağlıdır. Seviye boşsa ya da model kapalıysa Claude yedeği çalışır (Ocak hariç).

| Seviye | Ne için | Claude yedeği | Roller |
|---|---|---|---|
| `ekip-ust` | En zor işler: karar, güvenlik, veri kaybı riski | opus | Ece, Kaan, Bora, Volkan |
| `ekip-orta` | Dikkatli inceleme ve planlama | sonnet | Ada, Nur, Gül, Toprak, Fırat, Hande |
| `ekip-metin` | Metin ağırlıklı işler | sonnet | Ela, Umut, Ilgaz, Defne, Yeşim |
| `ekip-ceviri` | Çeviri | sonnet | Cem |
| `ekip-hafif` | Hızlı ve ucuz mekanik işler | haiku | (şimdilik rol yok) |
| `ekip-yerel` | Yalnız yerel model | yok (reddedilir) | Ocak |

## Ocak uyarısı

Ocak'ın yedeği Claude **değildir**: kişisel veri Claude'a gitmesin diye. Eklenti kurulu değilse ya da yerel model kapalıysa Ocak hiç çalışmaz, istek reddedilir. Bu makinede yerel model yoksa kişisel veri içeren işi Ocak'a verme.

## Kişisel ayar: `~/.claude/ekip/ayarlar.json`

`/ekip-kur` bu dosyayı yazar. Örnek (anahtar sende kalır):

```json
{
  "proxy": { "url": "http://127.0.0.1:8317", "key": "<proxy anahtarın>" },
  "yerel": { "url": "http://127.0.0.1:1234" },
  "seviyeler": { "ekip-metin": "<model adı>", "ekip-yerel": "<yerel model adı>" }
}
```

Bir seviyeye tek model ya da sıralı aday listesi yazılabilir (`"ekip-metin": ["gpt-…", "grok-…"]`). İstek anında proxy'de ilk bulunan aday kullanılır. Hiçbiri yoksa Claude yedeği çalışır. Böylece ekipte herkes kendi proxy'sinde olan modelle çalışır.

Dosya kişiseldir, **repoya girmez**. Dosya 600 izniyle yazılır; anahtar ekranda hep maskelenir.

## Repoya commit'lenecekler

`/ekip-kur` bittikten sonra bunları commit'le, ekip arkadaşların da aynı ekibi görsün:

- `.claude/agents/`
- `.claude/ekip.md`
- `.claude/ekip/yaz-siniri.sh` (rol ajanlarının yazma kancası buna bağlı; eklentisi olmayan arkadaşında da çalışır)
- `.claude/ekip/raporlar/.gitkeep` (raporlar klasörü boş da olsa repoda dursun)
- `CLAUDE.md` (eklenen `Ekip düzeni: .claude/ekip.md` satırı)

Commit'i `/ekip-kur` atmaz, sen atarsın.
