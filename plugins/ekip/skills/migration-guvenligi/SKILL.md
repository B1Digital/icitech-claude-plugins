---
name: migration-guvenligi
description: Use when reviewing or writing a database migration (schema change). Migration güvenlik kontrolü: geri alma, kilit, veri kaybı, sıra, canlı DB uyarısı.
---

# Migration güvenliği

Migration, veritabanı yapısını değiştiren betiktir (tablo, sütun, indeks ekleme/silme). Hatalı migration veri kaybettirir ya da servisi durdurur.

## Ne zaman
Yeni migration yazılırken ya da incelenirken; canlıya almadan önce.

## Uyarı: canlı veritabanı
Yerel `.env` canlı veritabanını gösterebilir; uygulamayı başlatmak migration'ı canlıya uygulayabilir. Proje kartını oku. Migration'ı çalıştırma, yalnız oku ve yorumla. Canlıya yazma işini ana oturum ya da kullanıcı yapar.

## Adımlar
1. **Ne yapıyor:** her ifadeyi tek tek say: ekleme (`ADD COLUMN`, `CREATE INDEX`), değiştirme (`ALTER TYPE`, `RENAME`), silme (`DROP`, `TRUNCATE`, `DELETE`).
2. **Veri kaybı:** `DROP`, `TRUNCATE`, `DELETE` WHERE'siz, sütun tipi daralması (metin -> sayı), `NOT NULL` ekleme (mevcut boş satırlar). Veri kaybı olasıysa Kritik.
3. **Geri alınabilirlik:** `down`/geri alma betiği var mı? Geri alma veriyi geri getirir mi, yoksa sadece yapıyı mı? Geri alınamayan migration için yedek planı iste.
4. **Kilit ve uzun işlem:** büyük tabloda `ALTER TABLE` kilit tutar; yazma/okuma bekler. Postgres'te `CREATE INDEX CONCURRENTLY`, sütunu önce NULL'lu ekleyip sonra doldurma, `NOT NULL`'u ayrı adımda ekleme gibi güvenli yollar var. Tablo boyutunu sor, tahmin etme.
5. **Sıra:** dosya numarası/zaman damgası öncekilerden büyük mü? Aynı numara iki dalda var mı (çakışma)? Bağımlı migration'lar doğru sırada mı? Uygulama kodu ile migration sırası uyumlu mu: eski kod yeni şemayla çalışır mı (dağıtım sırasında ikisi birlikte yaşar)?
6. **Tekrar çalıştırma:** `IF NOT EXISTS` / `IF EXISTS` var mı? İkinci çalıştırma hata verir mi?
7. **Test:** boş ve dolu bir kopyada denendi mi? Canlı değil, kopyada.

## Çıktı biçimi
Başta 3 satır özet. Sonra tablo:

| Dosya:satır | İfade | Risk | Önem | Öneri |
|---|---|---|---|---|

Sonda: "canlıya almadan önce şunlar yapılmalı" listesi (yedek, bakım penceresi, geri dönüş adımı).

## Yapma
- Migration'ı canlı veritabanında çalıştırma, uygulamayı başlatma.
- Mevcut, uygulanmış migration dosyasını değiştirmeyi önerme; yeni migration öner.
- "Güvenli" deme, tablo boyutunu ve kilidi bilmeden.
- Veritabanı parolasını ya da bağlantı dizesini rapora yazma.
