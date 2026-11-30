#!/usr/bin/env python3
"""ekip rol şablonlarını (ajan dosyalarını) denetler.

Kullanım: python3 sablon-kontrol.py <klasör>          (eklentinin kendi şablonları)
          python3 sablon-kontrol.py --proje <kök>    (projedeki .claude/agents)
Proje kipinde yalnız "Şablon: ekip/" satırı olan ajanlar denetlenir; rol bu satırdan okunur
(dosya adı farklı olabilir, ör. lunera-pm) ve .claude/ekip/yaz-siniri.sh çalıştırılabilir olmalıdır.
Her .md dosyası için hataları basar; hata varsa çıkış 1, yoksa çıktı boş ve çıkış 0.
Yalnız standart kütüphane (YAML kütüphanesi gerekmez).
"""
import os
import re
import sys

ADLAR = {
    "pm": "Ece", "cto": "Kaan", "guvenlik": "Bora", "pentest": "Toprak", "ux": "Ela",
    "ui-tasarim": "Gül", "qa": "Ada", "finans": "Nur", "satis": "Umut", "pazarlama": "Ilgaz",
    "destek": "Defne", "ceviri": "Cem", "yerel": "Ocak", "veritabani": "Volkan",
    "operasyon": "Fırat", "kvkk": "Hande", "yazar": "Yeşim",
}
# yerel: bilerek API'nin tanımadığı model adı; eklenti/yerel model yoksa ajan bulutta çalışmaz, hata verir.
YEREL_MODEL = "ekip-yerel"
SEVIYE_MODEL = {
    "ekip-ust": "opus", "ekip-orta": "sonnet", "ekip-metin": "sonnet",
    "ekip-ceviri": "sonnet", "ekip-hafif": "haiku", "ekip-yerel": YEREL_MODEL,  # yerelde Claude yedeği yok (R9)
}
ROL_SEVIYE = {
    "pm": "ekip-orta", "cto": "ekip-ust", "guvenlik": "ekip-ust", "pentest": "ekip-orta",
    "ux": "ekip-metin", "ui-tasarim": "ekip-orta", "qa": "ekip-orta", "finans": "ekip-orta",
    "satis": "ekip-metin", "pazarlama": "ekip-metin", "destek": "ekip-metin", "ceviri": "ekip-ceviri",
    "yerel": "ekip-yerel", "veritabani": "ekip-ust", "operasyon": "ekip-orta", "kvkk": "ekip-orta",
    "yazar": "ekip-metin",
}
ZORUNLU = ("name", "description", "tools", "model")
# Kapalıya düşer: betik yoksa ya da sıfır dışı dönerse yazma reddedilir.
KANCA = """command: 'sh "$CLAUDE_PROJECT_DIR/.claude/ekip/yaz-siniri.sh" || exit 2'"""
YASAK_SURUM = re.compile(r"claude-|gpt-|glm-|gemini|qwen|(opus|sonnet|haiku)-\d", re.IGNORECASE)


def ayir(metin):
    """Frontmatter'ı (üst düzey anahtarlar + skills listesi) ve gövdeyi döndürür."""
    satirlar = metin.split("\n")
    if not satirlar or satirlar[0].strip() != "---":
        return None, None, metin
    try:
        son = satirlar[1:].index("---") + 1
    except ValueError:
        return None, None, metin
    ham = "\n".join(satirlar[1:son])
    alanlar, anahtar = {}, None
    for s in satirlar[1:son]:
        m = re.match(r"^([A-Za-z_-]+):\s*(.*)$", s)
        if m:
            anahtar = m.group(1)
            alanlar[anahtar] = m.group(2).strip()
        elif anahtar == "skills" and re.match(r"^\s+-\s+\S", s):
            alanlar["skills"] = (alanlar["skills"] + ", " if alanlar["skills"] else "") + s.split("-", 1)[1].strip()
    return alanlar, ham, "\n".join(satirlar[son + 1:])


def denetle(yol, proje=False):
    hatalar = []
    dosya = os.path.basename(yol)
    rol = dosya[:-3]
    with open(yol, encoding="utf-8") as f:
        metin = f.read()
    alanlar, ham, govde = ayir(metin)
    if alanlar is None:
        return ["frontmatter yok ya da kapanmamış"]

    for a in ZORUNLU:
        if not alanlar.get(a):
            hatalar.append(f"frontmatter alanı eksik: {a}")

    if alanlar.get("name") and alanlar["name"] != rol:
        hatalar.append(f"name '{alanlar['name']}' dosya adıyla ({rol}) aynı değil")

    name = alanlar.get("name") or rol
    sablon = re.search(r"^Şablon: ekip/([a-z-]+)@\d+\.\d+\.\d+\s*$", govde, re.MULTILINE)
    if proje and sablon:
        name = sablon.group(1)  # projede ad farklı olabilir (lunera-pm); rol Şablon satırından
    elif sablon and sablon.group(1) != name:
        hatalar.append(f"Şablon satırındaki rol '{sablon.group(1)}', name '{name}' ile aynı değil")
    ad = ADLAR.get(name)
    aciklama = alanlar.get("description", "")
    if ad is None:
        hatalar.append(f"bilinmeyen rol: {name}")
    elif aciklama and not aciklama.startswith(f"{ad} — "):
        hatalar.append(f"description '{ad} — ' ile başlamalı")
    if len(aciklama) > 300:
        hatalar.append(f"description {len(aciklama)} karakter (en çok 300)")

    model = alanlar.get("model", "")
    if name == "yerel":
        if model != YEREL_MODEL:
            hatalar.append(f"yerel rolünde model '{YEREL_MODEL}' olmalı, '{model}' yazıyor")
    elif model and model not in ("opus", "sonnet", "haiku"):
        hatalar.append(f"model '{model}' geçersiz (opus, sonnet, haiku)")

    govde_satirlari = govde.lstrip("\n").split("\n")
    m = re.match(r"^Seviye: (ekip-[a-z]+)\s*$", govde_satirlari[0])
    if not m:
        hatalar.append("gövdenin 1. satırı 'Seviye: ekip-…' değil")
    elif m.group(1) not in SEVIYE_MODEL:
        hatalar.append(f"bilinmeyen seviye: {m.group(1)}")
    elif name in ROL_SEVIYE and m.group(1) != ROL_SEVIYE[name]:
        hatalar.append(f"{name} rolünün seviyesi {ROL_SEVIYE[name]} olmalı, '{m.group(1)}' yazıyor")
    elif name != "yerel" and model and SEVIYE_MODEL[m.group(1)] != model:
        hatalar.append(f"seviye {m.group(1)} için model {SEVIYE_MODEL[m.group(1)]} olmalı, '{model}' yazıyor")
    if len(govde_satirlari) < 2 or not sablon or govde_satirlari[1] != sablon.group(0).rstrip():
        hatalar.append("gövdenin 2. satırı 'Şablon: ekip/<rol>@<sürüm>' değil")

    if "/Users/" in metin or "~/" in metin:
        hatalar.append("mutlak yol var (/Users/ ya da ~/)")
    surum = YASAK_SURUM.search(metin)
    if surum:
        hatalar.append(f"belirli model sürüm adı var: '{surum.group(0)}'")

    araclar = [a.strip() for a in alanlar.get("tools", "").split(",")]
    if ("Write" in araclar or "Edit" in araclar) and KANCA not in ham:
        hatalar.append("Write/Edit var ama kapalıya düşen yaz-siniri.sh kancası yok")
    skills = [s for s in alanlar.get("skills", "").split(",") if s.strip()]
    if len(skills) > 2:
        hatalar.append(f"skills: alanında {len(skills)} skill (en çok 2)")
    if skills and "Skill" not in araclar:
        hatalar.append("skills: var ama tools'ta Skill yok")
    return hatalar


def main():
    args = sys.argv[1:]
    proje = args[:1] == ["--proje"]
    if proje:
        args = args[1:]
    if len(args) != 1 or not os.path.isdir(args[0]):
        print("kullanım: sablon-kontrol.py <klasör> | --proje <kök>", file=sys.stderr)
        return 2
    klasor = os.path.join(args[0], ".claude", "agents") if proje else args[0]
    hata_var, ekip_var = False, False
    for dosya in sorted(os.listdir(klasor)) if os.path.isdir(klasor) else []:
        if not dosya.endswith(".md"):
            continue
        yol = os.path.join(klasor, dosya)
        if proje:
            with open(yol, encoding="utf-8") as f:
                if "Şablon: ekip/" not in f.read():
                    continue  # ekip dışı ajan
            ekip_var = True
        for h in denetle(yol, proje):
            print(f"{dosya}: {h}")
            hata_var = True
    betik = os.path.join(args[0], ".claude", "ekip", "yaz-siniri.sh")
    if ekip_var and not (os.path.isfile(betik) and os.access(betik, os.X_OK)):
        print(".claude/ekip/yaz-siniri.sh yok ya da çalıştırılabilir değil (chmod +x)")
        hata_var = True
    return 1 if hata_var else 0


if __name__ == "__main__":
    sys.exit(main())
