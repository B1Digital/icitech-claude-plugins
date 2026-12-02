---
name: ekip-kur
description: Use when the user runs /ekip-kur or asks to set up / review the project's agent team (roles, models, proxy, local model). Projeye ekip kurar ya da mevcut ekibi gözden geçirir; hiçbir dosyayı göstermeden ve sormadan yazmaz.
---

# /ekip-kur — ekibi kur ya da gözden geçir

Bu komut iki iş yapar: projeye rol ajanlarını kurar ve kişinin model ayarını (`~/.claude/ekip/ayarlar.json`) hazırlar. Proje zaten kuruluysa (`.claude/ekip.md` varsa) önce 5. adımdaki gözden geçirmeyi yap, sonra yalnız istenen değişiklikler için 2–4. adımlara dön.

**Değişmez kurallar**
- Kullanıcıyla Türkçe, sade konuş (lise 3 öğrencisi anlar). Seçimleri `AskUserQuestion` ile sor; çoklu seçimde soru başına en çok 4 seçenek, gerekirse birkaç soru.
- Hiçbir dosyayı göstermeden ve onay almadan yazma. Var olan dosya farklıysa farkı göster, dosya başına sor.
- Proxy anahtarını asla ekrana yazma, okuma, `cat` etme. Anahtar yalnız aşağıdaki betikten geçer; betik onu maskeler (`…ab`).
- Commit, push yok. Kendiliğinden hiçbir şey kurma (eklenti, skill, model).
- `E` = eklenti kökü: `${CLAUDE_PLUGIN_ROOT}`; boşsa skill'in temel klasörünün (Base directory) iki üstü (`<skill klasörü>/../..`). Yardımcı betik: `python3 "$E/skills/ekip-kur/ekip-kur.py"`.

## 1. Superpowers var mı?

`grep -q '"superpowers@' ~/.claude/plugins/installed_plugins.json 2>/dev/null || find ~/.claude/plugins/cache -maxdepth 2 -type d -name superpowers | grep -q .` başarısızsa şunu söyle ve **dur**:
"Ekip, superpowers akışının üstüne kurulur. Önce kurun: `/plugin marketplace add obra/superpowers-marketplace` ve `/plugin install superpowers@superpowers-marketplace`, sonra `/ekip-kur`'u yeniden çalıştırın."

## 2. Projeyi tanı, rol öner

Oku: README, `CLAUDE.md`, paket dosyaları (`go.mod`, `package.json`, `*.csproj` …), üst klasör yapısı, `.claude/plans`, `.claude/agents`. Çıkar: kendi ürünümüz mü müşteri projesi mi, son kullanıcı arayüzü var mı, ödeme / kişisel veri / ücretli dış çağrı var mı, kaç dil var.

Sinyal → rol (rol kataloğu: pm=Ece, cto=Kaan, guvenlik=Bora, pentest=Toprak, ux=Ela, ui-tasarim=Gül, qa=Ada, finans=Nur, satis=Umut, pazarlama=Ilgaz, destek=Defne, ceviri=Cem, yerel=Ocak, veritabani=Volkan, operasyon=Fırat, kvkk=Hande, yazar=Yeşim):

| Sinyal | Roller |
|---|---|
| Her repo | `pm`; kod varsa `guvenlik` |
| `go.mod`, `*.csproj`, `package.json` + sunucu çatısı | `cto`, `qa` |
| `migrations/`, `Migrations/`, `*.sql`, `DbContext` | `veritabani` |
| `templates/`, `*.html`, react/vue/svelte/htmx, Expo, `*.xcodeproj`, `*.swift` | `ux`, `qa`; yeni ekran planlanıyorsa `ui-tasarim` |
| `Dockerfile`, `.github/workflows/`, `k8s/`, `Chart.yaml`, `*.tf` | `operasyon` |
| Yalnız manifest (kod yok) | `operasyon`, `guvenlik`; `pm` hafif; başka rol yok |
| Expo `app.json`, `ios/`, `android/`, `fastlane/`, `eas.json` | `operasyon` (mağaza), `ux`, `kvkk` (izinler) |
| `i18n/`, `locales/`, ≥2 dil dosyası, `*.resx` | `ceviri` |
| Ödeme (`iyzipay`, `B1Digital/pay`, stripe), `payment`, `invoice`, `subscription` | `finans`, `guvenlik` (zorunlu) |
| LLM/mesaj SDK'sı (`openai`, `genai`, WhatsApp, Twilio, SendGrid) | `finans`, `kvkk` (yurt dışı aktarım) |
| Kişisel veri alanları (`phone`, `email`, `tckn`, `guest`, `patient`, `location`) | `kvkk`; makinede yerel model varsa `yerel` |
| README/CLAUDE.md'de müşteri adı, `docs/` teslim belgesi | `yazar`; `satis`/`pazarlama` önerme |
| Kendi ürünü (landing, `pricing`, `signup`, paket/fiyat) | `satis`, `pazarlama`, `destek`, `finans` |
| Son kullanıcı arayüzü + kendi ürünü | `destek` |
| İnternete açık kendi ürünü + çalışan önizleme adresi | `pentest` |
| `platformio.ini`, `sdkconfig`, ESP-IDF | `pm`, `guvenlik`; "proje kartına kontrol listesi ekle" öner |
| Kütüphane (`main` yok, `pkg/`) | `cto`, `guvenlik`, `qa`, `yazar` |

Sinyal yoksa rolü önerme. Her önerilen rol için **tek satır gerekçe** yaz (bulduğun dosyayla: "`go.mod` + `net/http` → Kaan, Ada"). Sonra çoklu seçimle sor. `yerel` yalnız 3. adımda yerel sunucu bulunursa ya da kişi "kuracağım" derse önerilir; yoksa "bu makinede yerel model yok, Ocak önerilmez" de.

**Var olan ajanlar:** `.claude/agents/*.md` içinde bir katalog rolüne karşılık geleni bu sırayla bul: (1) gövdedeki `Şablon: ekip/<rol>@` satırı; (2) dosya adında ya da `name:` değerinde rol kısa adı ya da İngilizce karşılığı (`lunera-pm` → `pm`, `lunera-security` → `guvenlik`, `lunera-finance` → `finans`, `lunera-yerel` → `yerel` …); (3) en son açıklamadaki rol sözcükleri. Her rol en çok bir ajana eşlenir; iki aday varsa kullanıcıya sor. Eşleşmeyi listede göster ("`lunera-pm.md` → pm (Ece), adı korunur"). Eşleşmeyen ajanlara dokunma.

## 3. Modeller (kişinin ayarı, repoya girmez)

`python3 "$E/skills/ekip-kur/ekip-kur.py" kesif` çalıştır. Çıktı: ayar dosyası durumu, mevcut eşleme, proxy (kaynak `ayar` / `cpa` / `yok`, maskeli anahtar, `owned_by`'a göre gruplu modeller — Claude modelleri çıkarılmış) ve yerel sunucu (modeller + bağlam).

- Kaynak `cpa` ise (ayar dosyası yok, EasyCLIProxyAPI ayarı bulundu): "Bulunan proxy ayarı bu: `<url>`, anahtar `<maskeli>`. Kullanayım mı?" diye sor. Hayırsa proxy'siz devam et (`--proxy yok`).
- Proxy yok ya da kapalıysa: "Proxy yok; bütün seviyeler Claude ile çalışır" de. Bu normaldir, hiçbir şey kurdurma.
- **Aile kuralları** (sürüm numarası yazma; canlı listeden seç). Her seviyeye **sıralı aday listesi** öner: yönlendirici istek anında proxy'de ilk bulunan adayı kullanır, hiçbiri yoksa Claude yedeği. Listeye yalnız bu kişinin proxy'sinde olan modelleri koy; ailesi olmayanı atla. Her aileden en yeni sürümü al, gerekirse bir alt sürümü de ekle:
  - `ekip-ust`, `ekip-orta` → Claude: boş bırak.
  - **Grok (her seviyede):** yalnız genel sohbet modeli; adında `build`, `composer`, `multi-agent` ya da `non-reasoning` geçeni önerme.
  - `ekip-metin` → GPT/Codex → GLM → Grok.
  - `ekip-ceviri` → Gemini'nin güçlü sürümleri, güçlüden zayıfa (ör. `neon` → `hydrogen` → `carbon`). Grok önerme.
  - `ekip-hafif` → hızlı Gemini / Flash → hızlı Grok (`mini` / `fast` adlı sohbet modeli).
  - `ekip-yerel` → yalnız yerel sunucunun modelleri (proxy'deki model asla). Yerel sunucu yoksa "bu makinede yok", boş bırak.
- Listede uygun model yoksa o seviyeyi boş bırak (Claude yedeği). Embedding, görsel, video ve ses (tts/voice) modellerini önerme.
- **Yerel bağlam:** seçilen yerel modelin `baglam.yuklu` değeri 32768'den küçükse uyar ("yüklü bağlam X; LM Studio'da en az 32K ile yükleyin"). `baglam` "doğrulanamadı" ya da `yuklu` boşsa "bağlam doğrulanamadı, yüklerken en az 32K seçin" de.
- **Yeniden çalıştırmada:** mevcut eşlemedeki her adayın listede olup olmadığına bak. Yoksa "`<model>` artık listede yok" de; aynı ailede daha yeni sürüm varsa öner.

Öneriyi tablo olarak göster (seviye → aday listesi / "Claude" → bu seviyeyi kullanan, projede kurulu roller; rolü ajan dosyasındaki `Seviye:` satırından oku). Böylece kişi bir modeli seçince hangi rollerin etkileneceğini görür. Kullanıcı onaylasın ya da değiştirsin. `--seviyeler` eşlemenin **tamamıdır** (eskisinin yerine geçer): değişmeyen seviyeleri de geçir; boş ya da eksik seviye = Claude. `--proxy`: mevcut dosyadaki proxy'yi korumak için `ayar`, kullanıcı bulunan EasyCLIProxyAPI ayarına "evet" dediyse `cpa`, proxy'siz `yok`. Ayar dosyası bozuksa betik yazmayı reddeder; kullanıcıya düzeltmesini ya da silmesini söyle. Önce kuru çalıştır, çıktıyı göster, onay al, sonra yaz:

```
python3 "$E/skills/ekip-kur/ekip-kur.py" yaz --seviyeler '{"ekip-metin":["…","…"],"ekip-ceviri":["…","…"],"ekip-hafif":["…"],"ekip-yerel":"…"}' --proxy ayar|cpa|yok --yerel-url <url|yok> --kuru
```

Betik dosyayı 600 izniyle yazar, anahtarı çıktıda maskeler. Dosyayı başka yolla yazma.

## 4. Projeye yaz

Hedef listesi (göreli yollar, proje kökünden):

1. Seçilen her rol: `$E/sablonlar/roller/<rol>.md` → `.claude/agents/<rol>.md`, **olduğu gibi** (Ocak'ta `model: ekip-yerel` kalır). Var olan eşleşmiş ajan (ör. `lunera-pm.md`): dosya adı ve `name:` satırı korunur, geri kalan her şey şablondan gelir.
2. `$E/sablonlar/yaz-siniri.sh` → `.claude/ekip/yaz-siniri.sh`, sonra `chmod +x`.
3. `.claude/ekip/raporlar/.gitkeep` (boş).
4. `.claude/ekip.md`: `$E/sablonlar/ekip.md` iskeleti, 2. adımda öğrendiklerinle doldurulmuş (ekip tablosunda seçilen roller, gerekçe, ne zaman). Bilmediğin alanı `<…>` bırak, uydurma. Var olan projeye özel kuralları (`CLAUDE.md`'deki ajan kuralları, eski ajanlardaki projeye özel metin) "Projeye özel kurallar"a taşı ve bunu söyle.
5. Proje `CLAUDE.md`'sine (yoksa oluşturmayı sor) tek satır: `Ekip düzeni: .claude/ekip.md`. Satır zaten varsa ekleme.

Yazmadan önce: listeyi "yeni / değişecek / aynı" diye göster. Değişecek her dosya için `diff -u <var olan> <yeni>` göster ve dosya başına sor (evet / hayır). Elle yazılmış ya da eşleşmiş ajanlarda (ör. `lunera-*`) "hepsine evet" seçeneği verme; her biri ayrı onay. Yeni dosyaları toplu onayla yaz. Onaylanmayanı atla.

Yazdıktan sonra çalıştır ve sonucu göster: `python3 "$E/scripts/sablon-kontrol.py" --proje .` (çıkış 0 olmalı; değilse hatayı kullanıcıya söyle, düzeltmeyi öner).

## 5. Gözden geçirme (proje kuruluysa)

Her maddeyi ayrı sor; kendiliğinden hiçbir şey yapma.

- **Mevcut durum:** `.claude/ekip.md` ekip tablosu + ajan dosyaları + kişinin eşlemesi (`kesif` çıktısı) tek tabloda.
- **Kullanım:** `python3 "$E/skills/ekip-kur/ekip-kur.py" sayim .` — son 30 günde her ajan türünün kaç kez çağrıldığı (yalnız sayı; oturum içeriğini okuma). Alt ajanların kendi açtığı ajanlar ayrı dosyada tutuluyorsa sayılmaz; sayı yaklaşık, yalnız öneri içindir. Ekipte olup sıfır çağrılan rol → "çıkarma adayı".
- **İşe alım adayı:** sayımda sık geçen ama karşılığı ekipte olmayan iş türleri (ör. `general-purpose` ile tekrar tekrar çeviri yapılıyorsa → Cem) ve 2. adımdaki sinyal tablosunda yeni çıkan sinyaller.
- **Şablon sürümü:** projedeki her ajanın `Şablon: ekip/<rol>@<sürüm>` satırı eklentininkinden eskiyse farkı göster, güncellemeyi sor (4. adımdaki gibi; ad korunur).
- **Modeller:** 3. adımdaki "listede yok / yeni sürüm var" kontrolü.
- **Skill'ler:** kurulu pazar yerlerinde (`~/.claude/plugins/marketplaces/*`) rollerin işine yarayacak yeni skill ya da superpowers'ın yeni sürümü varsa öner; kurmayı kullanıcıya bırak.

## 6. Bitiş

Commit atma. Şunu söyle ve dosya listesini ver:
"Değişiklikleri commit'leyin: `.claude/agents/…`, `.claude/ekip.md`, `.claude/ekip/yaz-siniri.sh`, `.claude/ekip/raporlar/.gitkeep`, `CLAUDE.md`. `yaz-siniri.sh` repoda olmalı: rol ajanlarının yazma kancası ona bağlı, eklentisi olmayan ekip arkadaşında da çalışır. `~/.claude/ekip/ayarlar.json` kişiseldir, repoya girmez."
