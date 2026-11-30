---
name: canliya-alma-kontrol
description: Use before deploying to production to check secrets, migration order, rollback and health. Canlıya alma öncesi kontrol listesi.
---

# Canlıya alma kontrolü

Canlıya (üretim ortamına) çıkmadan önce yapılan son kontrol. Bu skill kontrol eder, canlıya çıkarmaz.

## Ne zaman
Dağıtım (deploy), sürüm etiketi, sunucu/konteyner güncellemesi, yapılandırma değişikliği öncesi.

## Adımlar
1. **Ne gidiyor:** değişiklik listesini çıkar (`git log` / fark). Planlanmayan değişiklik var mı?
2. **Sırlar:** parola, anahtar, token koda ya da imaja gömülü mü? `.env` repoda mı? Gerekli yeni ortam değişkenleri/secret'lar canlıda tanımlı mı? Eksik secret en sık dağıtım kırma nedenidir.
3. **Migration sırası:** yeni migration var mı? Varsa `migration-guvenligi` ile incelendi mi? Migration kodla uyumlu sırada mı: önce geriye uyumlu şema, sonra kod. Yedek alındı mı?
4. **Test ve derleme:** testler ve derleme (CI) yeşil mi? Kanıt olarak komut çıktısı ya da CI bağlantısı iste.
5. **Geri dönüş planı:** önceki çalışan sürüm hangisi? Tek komutla ya da adımla ona dönülür mü (önceki imaj etiketi, `kubectl rollout undo`, önceki sürüme deploy)? Migration geri alınabilir mi? Plan yoksa Kritik.
6. **Sağlık kontrolü:** dağıtımdan sonra neye bakılacak? Sağlık ucu (`/health`), temel bir istek, hata oranı, log. Hangi sonuç "başarılı" sayılır, hangisi geri dönüş sebebi?
7. **Sürüm etiketi:** değişiklik bir sürüm etiketiyle (tag) izlenebilir mi? İmaj/sürüm numarası "latest" değil mi?
8. **İletişim ve zaman:** yoğun saatte mi? Kullanıcıya haber gerekiyor mu? Bakım penceresi var mı?

## Çıktı biçimi
Karar satırı: `Hazır`, `Hazır, şu şartla ...` ya da `Hazır değil`. Sonra tablo:

| Kontrol | Durum (tamam/eksik/doğrulanmadı) | Kanıt | Önem |
|---|---|---|---|

Sonda geri dönüş adımları ve dağıtım sonrası bakılacaklar listesi.

## Yapma
- Canlıya deploy etme, push yapma, canlı sisteme yazma ya da istek atma; yalnız kontrol et ve raporla.
- Kanıt görmeden "tamam" yazma; göremediğini "doğrulanmadı" yaz.
- Sır değerini rapora yazma; yalnız "var/yok" ya da maskeli yaz.
- Geri dönüş planı olmadan "Hazır" deme.
