---
name: kvkk-denetim
description: Use when reviewing a feature, data flow or document for KVKK (Turkish data protection law) compliance. KVKK kontrol listesi; hukuki görüş değildir.
---

# KVKK denetim

Kişisel veri işleyen bir özelliği, veri akışını ya da metni KVKK (6698 sayılı Kişisel Verilerin Korunması Kanunu) açısından kontrol listesiyle tarar. Hukuki görüş değildir; risk işaretler.

## Ne zaman
Yeni veri toplayan form/alan, yeni üçüncü taraf servis, yurt dışına veri gönderen entegrasyon, log/saklama değişikliği, aydınlatma metni ya da gizlilik belgesi yazılırken.

## Uyarı: doğrulanmamış bilgi
KVKK md. 9 (yurt dışına aktarım) 2024'te değiştirildi. Değişikliğin ayrıntısı **DOĞRULANMADI**. Güncel metni https://www.mevzuat.gov.tr adresinden kontrol et. Değişiklik ayrıntısını kesin bilgi gibi yazma; "mevzuattan doğrulanmalı" de.

## Adımlar
1. **Veri envanteri:** hangi kişisel veri toplanıyor (kimlik, iletişim, konum, ödeme, görüntü)? Özel nitelikli veri var mı (sağlık, biyometrik, din, ceza)? Özel nitelikli veri daha sıkı kurala bağlıdır.
2. **İlkeler (md. 4):** hukuka uygun mu, doğru ve güncel mi, belirli amaçla mı, amaçla orantılı mı, gerektiği kadar mı saklanıyor?
3. **Hukuki sebep (md. 5-6):** açık rıza, kanunda öngörülme, sözleşme gereği, meşru menfaat gibi bir sebep var mı? Rıza gerekiyorsa açık, bilgilendirilmiş, serbest ve ayrı onay kutusuyla mı alınıyor?
4. **Aydınlatma (md. 10):** veri sorumlusu kim, amaç, kimlere aktarılıyor, toplama yöntemi, haklar yazılı mı? Veri toplanmadan önce gösteriliyor mu?
5. **Yurt dışı aktarım (md. 9):** veri yurt dışı sunucuya/servise gidiyor mu (bulut, e-posta, analitik, yapay zekâ API'si)? Dayanak ne? Güncel kural için yukarıdaki uyarıya bak.
6. **Güvenlik (md. 12):** erişim yetkisi, şifreleme, log'da veri, yedek, sızıntı bildirim süreci.
7. **Saklama ve imha:** saklama süresi tanımlı mı, süre dolunca silme/anonimleştirme var mı, saklama-imha politikası var mı?
8. **VERBİS:** veri sorumlusu siciline kayıt yükümlülüğü var mı (şirket büyüklüğü, işlenen veri)? Emin değilsen "kontrol edilmeli" yaz.
9. **İlgili kişi hakları (md. 11):** bilgi alma, düzeltme, silme taleplerine yanıt yolu var mı?

## Çıktı biçimi
Başta 3 satır özet (Kritik/Önemli/Küçük sayısı, en büyük risk). Sonra tablo:

| Madde | Bulgu | Kanıt (dosya:satır) | Önem | Öneri |
|---|---|---|---|---|

Sonda "kullanıcıya/hukukçuya sorulacaklar".

## Yapma
- "Uyumludur" ya da "yasaldır" deme; "şu riskler görüldü" de.
- Ceza tutarı, süre, madde numarası uydurma; emin değilsen "doğrulanmadı" yaz.
- Kodu ya da metni değiştirme; yalnız rapor yaz.
- Gerçek kişisel veriyi rapora yazma (`kisisel-veri-maskeleme`).
