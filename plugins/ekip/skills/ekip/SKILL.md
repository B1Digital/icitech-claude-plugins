---
name: ekip
description: Use when planning or executing a plan, or when the user asks a team member by name (Bora, Volkan, Ela…), in a project that has .claude/ekip.md. Ekip akışı: kim, ne zaman çalışır.
---

# Ekip akışı

Proje rol ajanlarıyla çalışıyor. Bu skill, rollerin superpowers akışında **ne zaman** ve **nasıl** çalışacağını söyler. Superpowers'ın kendi ajanlarını (uygulayıcı, inceleyici) değiştirmez; üstüne biner.

## 0. Önce kontrol

- Proje kökünde `.claude/ekip.md` (proje kartı) var mı? **Yoksa** sessiz kal. Yalnız bir kez `/ekip-kur` öner, sonra konuyu açma.
- Varsa kartı oku: ekip tablosu (rol, ad, ne zaman), projeye özel kurallar, "Uygulayıcı için not".
- Rol ajanları projenin `.claude/agents/` klasöründedir. Ajan türü = `.claude/agents/<dosya>.md` frontmatter `name:` değeri; rolü önce `Şablon: ekip/<rol>@` satırından, yoksa dosya adından bul. (Lunera'da adlar `lunera-<rol>`.)

## 1. Adlar

pm=Ece, cto=Kaan, guvenlik=Bora, pentest=Toprak, ux=Ela, ui-tasarim=Gül, qa=Ada, finans=Nur, satis=Umut, pazarlama=Ilgaz, destek=Defne, ceviri=Cem, yerel=Ocak, veritabani=Volkan, operasyon=Fırat, kvkk=Hande, yazar=Yeşim.

Kullanıcı adla çağırırsa ("Bora'ya sor", "Volkan baksın") adı role çevir, o rolün ajanını çalıştır. Kartta o rol yoksa söyle ve `/ekip-kur` öner; kendiliğinden ekleme.

## 2. Akış

| Aşama | Kim |
|---|---|
| Plan yazılınca, superpowers preflight'tan önce | **Ece**: kabul listesi + hangi rollerin alınacağı (kararı Ece verir, kullanıcıya sorulmaz). Seçilenler: Kaan (mimari), Gül (yeni ekran), Ela (ekran listesi), Ada (test planı), Hande (yeni veri alanı), Umut, Ilgaz |
| Her görevden sonra | Superpowers görev incelemesi her zaman. Ek olarak yalnız ilgili görevde, görev inceleyiciyle paralel ve aynı paketle: Volkan (migration), Bora (kimlik, yetki, ödeme), Nur (ödeme, maliyet) |
| Sonda | Superpowers'ın son bütün dal incelemesi ile **paralel**: Bora her planda; seçildiyse Ela, Ada, Volkan, Fırat, Hande, Nur, Defne, Yeşim, Toprak |
| Düzeltmeden sonra | **Ece** her ölçütü kanıtla işaretler ve kapatır |
| Her an, istenirse | Cem (çeviri), Ocak (yerel iş) |

Görev listesine (subagent-driven-development) seçilen her rolün adımını ekle: hangi rol, hangi görevden sonra ya da sonda, neye bakacak.

## 3. Sonda paralel denetim

1. Superpowers'ın `references/final-review.md` adımında son inceleme paketini üret (superpowers SDD skill'inin `scripts/review-package` betiği). Çıkan **dosya yolunu** hem son inceleyiciye hem her denetçiye ver. Denetçi diff'i yeniden çıkarmaz.
2. Son inceleyiciyi ve denetçileri **aynı anda** (tek mesajda) çalıştır.
3. Denetçilerin Critical/Important bulgularını son incelemeninkilerle **tek listede** birleştir. Tek bir düzeltme alt ajanı hepsini düzeltir. İkinci düzeltme dalgası yoktur; açma.
4. Sıra: son bütün-dal incelemesi + ekip denetçileri (paralel) → tek düzeltme dalgası → superpowers'ın tek kapsamlı yeniden incelemesi (`review-package PLAN FIX_BASE HEAD` + re-review) → Ece kanıtla kapatır.
5. Park edilen denetçi bulguları ledger'a `Ruling:` satırıyla yazılır; kapanışta "verdiğim kararlar" listesinde kullanıcıya gösterilir.

## 4. Alt ajana ne yazılır

Controller'ın çalıştırdığı her uygulayıcı ve inceleyici promptu şunları taşır:

- "Commit atma; ana oturum atar."
- "pkill/killall yok." "Canlı sisteme yazma yok."
- Ekip listesi (rol, ad) ve plan dosyasının yolu.
- Kartın "Projeye özel kurallar" bölümünden ilgili satırlar.

Commit kuralı: uygulayıcı alt ajan commit atmaz. Ana oturum (controller) her görevin sonunda, inceleme paketi üretmeden önce o görevin değişikliklerini commit'ler; plan onayı commit izni sayılır, böylece superpowers'ın görev başına commit ve review-package düzeni korunur. Push, deploy, yayın yalnız kullanıcı açıkça isteyince.

## 5. Raporlar

- Rol ajanı raporunu `.claude/ekip/raporlar/<YYYY-MM-DD>-<rol>-<iş>.md` dosyasına yazar. Rol ajanları yalnız oraya yazabilir (kanca engeller).
- Ajan kısa özet döner; ayrıntı için dosyayı **sen** oku.
- Write aracı olmayan rolün (ör. Bora) raporunu ana oturum dosyaya koyar.
- Bulguları kodlayan ajana düzelttir. Rol ajanı kod değiştirmez.

## 6. Ocak (yerel)

- Yalnız kişisel veri içeren iş için ve yalnız kişinin makinesinde yerel model varsa.
- İstek reddedilirse ("Bu makinede yerel model yok…"): işi kişisel veri **olmadan** ana oturumda yap. Aynı işi asla bulut rolüne (Cem, Kaan…) yönlendirme.

## Yapma

- Kartta olmayan rolü kendiliğinden çalıştırma.
- Kullanıcıya sormadan ajan dosyası yazma ya da değiştirme (bu `/ekip-kur`'un işi).
- İki ayrı inceleme düzeni kurma: superpowers incelemesi esastır, roller ona eklenir.
