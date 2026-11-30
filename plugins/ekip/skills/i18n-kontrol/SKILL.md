---
name: i18n-kontrol
description: Use when checking translation files for missing keys, broken placeholders or untranslated text. Dil dosyası denetimi: anahtar eşleşmesi, yer tutucu, HTML etiketi, çevrilmemiş metin.
---

# i18n kontrol

Çeviri dosyasını kaynak dosyayla karşılaştırır. Mekanik iştir; betikle yapılır, model yorumu gerekmez.

## Ne zaman
Yeni dil eklendi, kaynak metin değişti ya da çeviri teslim edildi. Commit öncesi.

## Adımlar
1. Kaynak dosyayı (genelde `tr` ya da `en`) ve hedef dosyayı bul. Biçimi anla: JSON, YAML, `.po`, `.resx`, `.properties`.
2. **Anahtar eşleşmesi:** kaynakta olup hedefte olmayan = eksik. Hedefte olup kaynakta olmayan = fazla (yetim). İkisini ayrı listele. İç içe anahtarları düzleştirip karşılaştır.
3. **Boş değer:** hedefte `""` ya da `null` olan anahtarları listele.
4. **Yer tutucu:** kaynak ve çeviride aynı yer tutucular, aynı sayıda bulunmalı. Aileleri:
   - `%s %d %v %f`, `%1$s`
   - `{name}`, `{0}`, `{{.X}}`, `{{name}}`, `${x}`
   - ICU: `{count, plural, one {...} other {...}}` (dal adları ve iç yer tutucular korunmalı)
   Çeviride kaybolan, eklenen ya da adı çevrilen yer tutucu hatadır.
5. **HTML etiketi:** `<b>`, `<a href>`, `<br>` gibi etiketler aynı sayıda ve sırada kapanmalı. Öznitelik değerleri (URL) değişmemeli.
6. **Çevrilmemiş metin:** hedef değer kaynakla birebir aynıysa işaretle. Meşru istisnalar (marka adı, "OK", kısaltma, sayı) ayrı "olabilir" listesine gider.
7. **Kaynak dil kalıntısı:** hedefte kaynak dile ait harfler/kelimeler (örn. Türkçe karakterler başka dilde) varsa işaretle.
8. Mümkünse bunu küçük bir betikle yap (jq, python, go). Betiği repoya ekleme; yalnız çıktıyı raporla.

## Çıktı biçimi
Başta 3 satır özet (kaç eksik, kaç bozuk yer tutucu, kaç çevrilmemiş). Sonra tablo:

| Dosya | Anahtar | Sorun | Kaynak | Hedef |
|---|---|---|---|---|

Sorun türleri: `eksik`, `fazla`, `boş`, `yer-tutucu`, `html`, `çevrilmemiş`, `kalıntı`. Sonda "başka rol için not" varsa tek satır.

## Yapma
- Dosyayı kendin düzeltme; yalnız raporla (düzeltmeyi çeviriyi yapan rol yapar).
- Çeviri kalitesi ya da üslup hakkında yorum yapma; kapsam dışı.
- Kişisel veri içeren metni rapora tam yazma; maskele.
- "Hepsi tamam" deme, çalıştırdığın komutun çıktısını göstermeden.
