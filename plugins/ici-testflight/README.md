# ici-testflight

Teslim edilen bir Flutter uygulamasını tek komutla ICI TECH hesabından TestFlight'a çıkarır.

Kullanım: uygulama klasörünü verip "bunu tf çık" demek yeterli.

```
@~/Downloads/oyun_klasoru bunu tf çık
```

## Ne yapar

1. Klasörü inceler: bundle ID, flavor ve teslim notları.
2. `/Volumes/MacMini/projects` içinde aynı bundle ID'li proje arar.
   - Varsa eskisini Çöp'e taşır, yenisini koyar; git geçmişi ve fastlane korunur.
   - Yoksa projects'e kopyalar.
3. Info.plist'i hazırlar:
   - şifreleme sorusu: `ITSAppUsesNonExemptEncryption=false`
   - iPad tam ekran ve yön ayarları: yükleme hatası çıkmaz
   - imza takımı: ICI TECH
   - UIScene yaşam döngüsü: yoksa eklenir; iOS 27'de uygulama açılmama hatasını önler
4. fastlane kurar (`fastlane ios ici_beta`).
5. Uygulama App Store Connect'te yoksa `fastlane produce` ile kaydını açar. Apple ID 2FA isterse terminalde kod girilir.
6. Build alır, TestFlight'a yükler ve işlenmesini bekler.
7. Test gruplarını kurar:
   - internal `test` grubu: yerel ayardaki testçiler, tüm build'lere erişimle
   - `Public Beta` grubu: public link açılır, build beta incelemesine gönderilir
8. Sürüm, build ve public link'i raporlar.

## Gereksinimler

- macOS, Xcode, Flutter, CocoaPods, fastlane
- App Store Connect API anahtarı (`.p8` içeren `api_key.json`)
- `fastlane produce` için Apple ID oturumu
- Makineye özel ayar dosyası `~/.fastlane/ici_testflight.json`. Repoda değildir, repoya konmaz:

```json
{
  "apple_id": "ornek@firma.com",
  "asc_key_path": "~/.fastlane/hesap/api_key.json",
  "team_id": "XXXXXXXXXX",
  "itc_team_id": "123456789",
  "internal_testers": ["Ad Soyad", "Ad Soyad"],
  "reference_app": "com.firma.mevcutapp",
  "projects_dir": "/Volumes/MacMini/projects"
}
```

`reference_app`: beta inceleme iletişim bilgisi ve geri bildirim e-postası bu uygulamadan kopyalanır.
