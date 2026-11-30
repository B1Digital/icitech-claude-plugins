#!/usr/bin/env python3
"""/ekip-kur yardımcısı. Proxy anahtarı hiçbir çıktıda görünmez (maskelenir).

  ekip-kur.py kesif                 ayarları, EasyCLIProxyAPI ayarını, proxy ve yerel model listesini JSON basar
  ekip-kur.py yaz --seviyeler JSON [--proxy ayar|cpa|yok] [--yerel-url URL|yok] [--kuru]
                                    ~/.claude/ekip/ayarlar.json yazar (izin 600); --kuru yalnız gösterir
  ekip-kur.py sayim <proje-kök> [gün]   son N günün oturum kayıtlarında subagent_type sayısı (içerik basılmaz)

Yalnız standart kütüphane. HOME ortam değişkenine göre çalışır (testte sahte HOME verilir).
"""
import glob
import json
import os
import re
import sys
import time
import urllib.request

SEVIYELER = ("ekip-ust", "ekip-orta", "ekip-metin", "ekip-ceviri", "ekip-hafif", "ekip-yerel")
YEREL_VARSAYILAN = "http://127.0.0.1:1234"


def home():
    return os.environ["HOME"]


def ayar_yolu():
    return os.path.join(home(), ".claude", "ekip", "ayarlar.json")


def cpa_yolu():
    return os.path.join(home(), "Library", "Application Support", "com.cpa.gui", "cpa-core", "config.yaml")


def maskele(k):
    return ("…" + k[-2:]) if k and len(k) > 8 else ("***" if k else "")


def ayar_oku():
    try:
        with open(ayar_yolu(), encoding="utf-8") as f:
            j = json.load(f)
        return j if isinstance(j, dict) else None
    except (OSError, ValueError):
        return None


def cpa_oku():
    """EasyCLIProxyAPI config.yaml: server.host/port ve access.api-keys'in ilki. YAML kütüphanesi gerekmez."""
    try:
        with open(cpa_yolu(), encoding="utf-8") as f:
            satirlar = f.read().split("\n")
    except OSError:
        return None
    bolum, host, port, key = None, "127.0.0.1", None, None
    for i, s in enumerate(satirlar):
        if re.match(r"^[A-Za-z]", s):
            bolum = s.split(":")[0]
            continue
        m = re.match(r"^  ([a-z-]+):\s*(.*?)\s*(#.*)?$", s)
        if not m:
            continue
        a, d = m.group(1), m.group(2).strip("\"'")
        if bolum == "server" and a == "host" and d:
            host = d if d not in ("0.0.0.0", "") else "127.0.0.1"
        elif bolum == "server" and a == "port" and d:
            port = d
        elif bolum == "access" and a == "api-keys" and key is None:
            if d.startswith("["):  # satır içi liste
                ogeler = [x.strip().strip("\"'") for x in d.strip("[]").split(",") if x.strip()]
                key = ogeler[0] if ogeler else None
            else:  # blok liste: sonraki "- x" satırı
                for t in satirlar[i + 1:]:
                    b = re.match(r"^\s+-\s*(.+?)\s*$", t)
                    if b:
                        key = b.group(1).strip("\"'")
                        break
                    if t.strip() and not t.strip().startswith("#"):
                        break
    if not port or not key:
        return None
    return {"url": f"http://{host}:{port}", "key": key}


def getir(url, key=None):
    istek = urllib.request.Request(url, headers={"Authorization": f"Bearer {key}"} if key else {})
    with urllib.request.urlopen(istek, timeout=4) as r:
        return json.load(r)


def proxy_kaynagi(ayar):
    if ayar and isinstance(ayar.get("proxy"), dict) and ayar["proxy"].get("url") and ayar["proxy"].get("key"):
        return "ayar", ayar["proxy"]
    cpa = cpa_oku()
    return ("cpa", cpa) if cpa else ("yok", None)


def kesif():
    ayar = ayar_oku()
    kaynak, proxy = proxy_kaynagi(ayar)
    sonuc = {
        "ayar_dosyasi": "var" if ayar else ("bozuk" if os.path.exists(ayar_yolu()) else "yok"),
        "seviyeler": (ayar or {}).get("seviyeler", {}),
        "proxy": {"kaynak": kaynak},
    }
    if proxy:
        sonuc["proxy"].update(url=proxy["url"], anahtar=maskele(proxy["key"]))
        try:
            gruplar = {}
            for m in getir(proxy["url"].rstrip("/") + "/v1/models", proxy["key"]).get("data", []):
                sahip = m.get("owned_by") or "bilinmiyor"
                if sahip.lower() != "anthropic":  # Claude modelleri önerilmez (Claude yedeği zaten var)
                    gruplar.setdefault(sahip, []).append(m.get("id"))
            sonuc["proxy"].update(durum="açık", modeller=gruplar)
        except Exception as e:
            sonuc["proxy"].update(durum=f"ulaşılamadı ({type(e).__name__})")
    yurl = ((ayar or {}).get("yerel") or {}).get("url") or YEREL_VARSAYILAN
    sonuc["yerel"] = {"url": yurl}
    try:
        ids = [m.get("id") for m in getir(yurl.rstrip("/") + "/v1/models").get("data", [])]
        baglam = {}
        try:  # LM Studio'ya özel uç; başka sunucuda yoksa bağlam doğrulanamaz
            for m in getir(yurl.rstrip("/") + "/api/v0/models").get("data", []):
                baglam[m.get("id")] = {"yuklu": m.get("loaded_context_length"), "en_cok": m.get("max_context_length"), "durum": m.get("state")}
        except Exception:
            pass
        sonuc["yerel"].update(durum="açık", modeller=[{"id": i, "baglam": baglam.get(i, "doğrulanamadı")} for i in ids])
    except Exception:
        sonuc["yerel"].update(durum="bu makinede yok")
    print(json.dumps(sonuc, ensure_ascii=False, indent=2))
    return 0


def yaz(args):
    deger = lambda ad: args[args.index(ad) + 1] if ad in args and args.index(ad) + 1 < len(args) else None
    try:
        seviyeler = json.loads(deger("--seviyeler") or "")
    except ValueError:
        print("--seviyeler geçerli JSON değil", file=sys.stderr)
        return 2
    if not isinstance(seviyeler, dict) or any(k not in SEVIYELER or not isinstance(v, str) for k, v in seviyeler.items()):
        print(f"--seviyeler yalnız şu anahtarları alır: {', '.join(SEVIYELER)}", file=sys.stderr)
        return 2
    eski = ayar_oku() or {}
    yeni = {k: v for k, v in eski.items() if k not in ("proxy", "yerel", "seviyeler")}
    secim = deger("--proxy") or "ayar"
    kaynak, proxy = proxy_kaynagi(eski) if secim == "ayar" else (("cpa", cpa_oku()) if secim == "cpa" else ("yok", None))
    if secim != "yok" and not proxy:
        print(f"proxy kaynağı '{secim}' bulunamadı", file=sys.stderr)
        return 2
    if proxy:
        yeni["proxy"] = {"url": proxy["url"], "key": proxy["key"]}
    yurl = deger("--yerel-url") or (eski.get("yerel") or {}).get("url")
    if yurl and yurl != "yok":
        yeni["yerel"] = {"url": yurl}
    yeni["seviyeler"] = {k: v for k, v in seviyeler.items() if v}  # boş = Claude yedeği
    gorunen = json.loads(json.dumps(yeni))
    if "proxy" in gorunen:
        gorunen["proxy"]["key"] = maskele(gorunen["proxy"]["key"])
    if "--kuru" not in args:
        os.makedirs(os.path.dirname(ayar_yolu()), mode=0o700, exist_ok=True)
        fd = os.open(ayar_yolu(), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(yeni, f, ensure_ascii=False, indent=2)
        os.chmod(ayar_yolu(), 0o600)  # dosya önceden varsa izni de düzelt
    print(json.dumps({"yazildi": "--kuru" not in args, "dosya": ayar_yolu(), "icerik": gorunen}, ensure_ascii=False, indent=2))
    return 0


def sayim(kok, gun=30):
    klasor = os.path.join(home(), ".claude", "projects", re.sub(r"[^A-Za-z0-9]", "-", os.path.abspath(kok)))
    sinir, sayilar, dosya_sayisi = time.time() - gun * 86400, {}, 0
    for yol in glob.glob(os.path.join(klasor, "*.jsonl")):
        if os.path.getmtime(yol) < sinir:
            continue
        dosya_sayisi += 1
        with open(yol, encoding="utf-8", errors="replace") as f:
            for satir in f:
                for ad in re.findall(r'"subagent_type"\s*:\s*"([^"]+)"', satir):
                    sayilar[ad] = sayilar.get(ad, 0) + 1
    print(json.dumps({"klasor": klasor, "gun": gun, "oturum": dosya_sayisi, "sayilar": dict(sorted(sayilar.items(), key=lambda x: -x[1]))}, ensure_ascii=False, indent=2))
    return 0


def main():
    a = sys.argv[1:]
    if a[:1] == ["kesif"]:
        return kesif()
    if a[:1] == ["yaz"]:
        return yaz(a[1:])
    if a[:1] == ["sayim"] and len(a) in (2, 3):
        return sayim(a[1], int(a[2]) if len(a) == 3 else 30)
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
