---
name: kisisel-veri-maskeleme
description: Use when personal data (phone, e-mail, national ID, card, IBAN) must appear in a report, log or sample. Kişisel veriyi rapora/log'a yazmadan önce maskeleme kuralları.
---

# Kişisel veri maskeleme

Rapora, log'a, örneğe ya da çıktıya kişisel veri yazmadan önce maskele. Kural: gerekmiyorsa hiç yazma; gerekiyorsa kimliği çıkaran kısmı gizle.

## Ne zaman
Gerçek müşteri/misafir/kullanıcı verisi içeren dosya, veritabanı çıktısı, log ya da ekran görüntüsü raporlanırken.

## Kurallar (kalıp -> maske)
- **TR telefon** (`+90 5xx xxx xx xx`, `05xx...`, `5xx...`): yalnız son 2 hane kalır. `+90 5** *** ** 42`.
- **E-posta:** yerel kısmın ilk harfi + `***`, alan adı kalır. `a***@ornek.com`. Alan adı da kişiye özelse (şirket adı) `***` yap.
- **TCKN** (11 hane): ilk 2 + son 2 kalır. `12*******90`. Tam TCKN hiçbir yere yazılmaz.
- **Kart numarası (PAN)** (13-19 hane): yalnız son 4 kalır. `**** **** **** 1234`. CVV, son kullanma tarihi, manyetik veri hiç yazılmaz.
- **IBAN** (`TR` + 24 hane): ilk 4 + son 4 kalır. `TR12 **** **** **** **** **12 34`.
- **Ad-soyad:** baş harfler. `A. Y.`
- **Adres:** yalnız il/ilçe kalır; sokak, kapı no silinir.
- **Kimlik doğrulama sırları** (parola, token, API anahtarı, oturum çerezi): hiç yazılmaz, `[SIR]` yaz.

## Adımlar
1. Rapora girecek her değeri tara: yukarıdaki kalıplardan birine uyuyor mu?
2. Uyanı maskele. Aynı kişi birden çok yerde geçiyorsa aynı maskeyi kullan, böylece olaylar bağlanabilir.
3. Maskelediğini sayfa başına not et: "Kişisel veri maskelendi."
4. Betikle toplu yapıyorsan düzenli ifadeyi (regex) önce 3-4 uydurma örnekte dene; yanlış pozitif (sipariş no gibi) ve kaçan veriyi kontrol et.

## Çıktı biçimi
Maskeli metin + sonda tek satır: "Maskelenen türler: telefon 3, e-posta 2 ...". Ham değeri hiçbir yerde tekrarlama.

## Yapma
- Ham değeri "karşılaştırma için" bile rapora yazma.
- Maskeyi geri çözülebilir yapma (kısa hash'i tahmin edilebilir değerde kullanma).
- Kişisel veriyi dış servise (arama, çeviri, paylaşım) gönderme.
- Maskeleme yetmiyorsa (veri çok ayırt edici) tamamen çıkar ve "çıkarıldı" yaz.
