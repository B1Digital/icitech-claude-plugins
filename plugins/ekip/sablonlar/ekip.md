# Ekip kartı — <proje adı>

Bu dosya projenin ekip kartıdır. Rol ajanları (`.claude/agents/*.md`) işe başlamadan önce bunu okur. Projeye özel her şey buradadır; rol dosyalarında yoktur. `/ekip-kur` doldurur, elle de düzeltilebilir.

## Proje

- **Ne:** <tek cümle: ürün ya da iş ne yapıyor>
- **Kimin:** <kendi ürünümüz / müşteri projesi (müşteri adı)>
- **Yığın:** <dil, çatı, veritabanı>
- **Son kullanıcı:** <kim kullanıyor, ne kadar teknik; yoksa "yok (kütüphane/altyapı)">

## Karakter

- **Kişisel veri:** <var/yok; hangi veriler (ad, telefon, konuşma…)>
- **Veri sorumlusu:** <biz / müşteri (biz veri işleyeniz)>
- **Ödeme ya da ücretli dış çağrı:** <var/yok; hangileri>
- **Canlı riski:** <ör. "uygulamayı açmak canlı veritabanına migration uygular" ya da "yerel test veritabanı var">
- **Yerel model:** bu projede kişisel veri işi yalnız yerel modeli olan üyede Ocak'a (`yerel`) verilir; eklentisi ya da yerel modeli olmayan üyede Ocak çalışmaz, iş kişisel veri olmadan ana oturuma verilir.
- **Diller:** <kaynak dil ve hedef diller; yoksa "tek dil">

## Ekip

| Rol | Ad | Gerekçe | Ne zaman |
|---|---|---|---|
| `pm` | Ece | Her proje: kabul ölçütleri ve rol kararı | başta + sonda |
| `guvenlik` | Bora | <neden> | sonda (+ kimlik/ödeme görevi sonrası) |
| `<rol>` | <Ad> | <tek satır gerekçe> | <başta / Görev N sonrası / sonda / isteğe bağlı> |

Rolü adıyla çağırın: "Bora'ya sor" → `guvenlik` ajanı. Raporlar `.claude/ekip/raporlar/<YYYY-MM-DD>-<rol>-<iş>.md` dosyasına yazılır.

## Projeye özel kurallar

- <ör. issue kuralı, ilerleme dosyası, dil dosyası teslim kuralı>
- <ör. pentest için müşterinin yazılı izni: var/yok>
- <terim sözlüğü: çevrilmeyecek ürün ve marka adları>

## Önemli yollar ve komutlar

- **Plan klasörü:** <yol>
- **Test komutu:** <ör. `go test ./...`>
- **Test veritabanı:** <adres ya da "yok">
- **Yerel/önizleme adresi:** <ör. `http://localhost:8080`; yoksa "yok">
- **Test hesapları ve kullanıcı rolleri:** <nerede yazılı>
- **Tasarım kaynağı:** <ör. tasarım dosyası, tasarım sistemi>
- **Migration klasörü:** <yol; otomatik uygulanıyor mu>
- **Dil dosyaları:** <yol>
- **Eski güvenlik raporları:** <yol>
- **Belge klasörü:** <yol>

## Uygulayıcı için not

- Uygulayıcı ve rol ajanları commit atmaz. Ana oturum her görevin sonunda, incelemeden önce o görevi commit'ler; plan onayı commit izni sayılır. Push, deploy, yayın yalnız açıkça istenirse.
- `pkill` / `killall` yok.
- Canlı sisteme (veritabanı, `.env`, bulut, ödeme sağlayıcısı, mesajlaşma API'si) yazma yok.
