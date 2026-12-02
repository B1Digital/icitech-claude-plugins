#!/usr/bin/env python3
"""/ekip-kur yardımcısı. Proxy anahtarı hiçbir çıktıda görünmez (maskelenir).

  ekip-kur.py kesif                 ayarları, EasyCLIProxyAPI ayarını, proxy ve yerel model listesini JSON basar
  ekip-kur.py yaz --seviyeler JSON (değer: model ya da sıralı aday listesi) [--proxy ayar|cpa|yok] [--yerel-url URL|yok] [--kuru]
                                    ~/.claude/ekip/ayarlar.json yazar (izin 600); --kuru yalnız gösterir.
                                    --seviyeler eşlemenin TAMAMIdır (eskisinin yerine geçer). --proxy ayar (varsayılan)
                                    yalnız mevcut dosyadaki proxy'yi korur; cpa ayarı yalnız --proxy cpa ile alınır.
  ekip-kur.py sayim <proje-kök> [gün]   son N günün oturum kayıtlarında subagent_type sayısı (içerik basılmaz)

Yalnız standart kütüphane. HOME ortam değişkenine göre çalışır (testte sahte HOME verilir).
"""
import glob
import json
import os
import re
import sys
import tempfile
import time
import urllib.parse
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


def ayar_proxy(ayar):
    p = (ayar or {}).get("proxy")
    return p if isinstance(p, dict) and p.get("url") and p.get("key") else None


def proxy_kaynagi(ayar):
    """Yalnız keşif için: ayar dosyasında proxy yoksa cpa ayarı aday olarak gösterilir (yazmaz)."""
    if ayar_proxy(ayar):
        return "ayar", ayar_proxy(ayar)
    cpa = cpa_oku()
    return ("cpa", cpa) if cpa else ("yok", None)


def claude_mu(mid):
    """Tek kural (yonlendir.ts ve ajanlar paneliyle aynı): adında claude geçen ya da Claude takma adı olan model Claude'dur."""
    k = (mid or "").lower()
    return "claude" in k or k in ("opus", "sonnet", "haiku")


def bu_makine(url):
    """Yerel model adresi bu makinede mi (kişisel veri dışarı çıkmasın)."""
    try:
        return urllib.parse.urlsplit(url).hostname in ("127.0.0.1", "localhost", "::1")
    except ValueError:
        return False


def uygun(mid):
    """Önerilecek model mi: Claude kişinin kendi Claude Code'undan gider (proxy'den asla); görsel/video/ses/embedding modeli sohbet yapmaz."""
    k = (mid or "").lower()
    return bool(k) and not claude_mu(k) and not any(x in k for x in ("image", "video", "tts", "voice", "embed"))


def grupla(data):
    gruplar = {}
    for m in data:
        sahip = m.get("owned_by") or "bilinmiyor"
        if sahip.lower() != "anthropic" and uygun(m.get("id")):
            gruplar.setdefault(sahip, []).append(m.get("id"))
    return gruplar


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
            gruplar = grupla(getir(proxy["url"].rstrip("/") + "/v1/models", proxy["key"]).get("data", []))
            sonuc["proxy"].update(durum="açık", modeller=gruplar)
        except Exception as e:
            sonuc["proxy"].update(durum=f"ulaşılamadı ({type(e).__name__})")
    yurl = ((ayar or {}).get("yerel") or {}).get("url") or YEREL_VARSAYILAN
    sonuc["yerel"] = {"url": yurl}
    try:
        ids = [m.get("id") for m in getir(yurl.rstrip("/") + "/v1/models").get("data", []) if uygun(m.get("id"))]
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
    metin_mi = lambda v: isinstance(v, str) or (isinstance(v, list) and all(isinstance(x, str) for x in v))
    if not isinstance(seviyeler, dict) or any(k not in SEVIYELER or not metin_mi(v) for k, v in seviyeler.items()):
        print(f"--seviyeler yalnız şu anahtarları alır: {', '.join(SEVIYELER)}", file=sys.stderr)
        return 2
    eski = ayar_oku()
    if eski is None and os.path.exists(ayar_yolu()):
        print(f"{ayar_yolu()} bozuk (geçerli JSON değil); üzerine yazmıyorum. Dosyayı düzeltin ya da silin.", file=sys.stderr)
        return 1
    eski = eski or {}
    yeni = {k: v for k, v in eski.items() if k not in ("proxy", "yerel", "seviyeler")}
    secim = deger("--proxy") or "ayar"
    if secim not in ("ayar", "cpa", "yok"):
        print("--proxy yalnız ayar, cpa ya da yok olabilir", file=sys.stderr)
        return 2
    # cpa ayarı yalnız açıkça --proxy cpa ile (kullanıcı onayından sonra) kullanılır; "ayar" yalnız mevcut dosyaya bakar.
    proxy = ayar_proxy(eski) if secim == "ayar" else (cpa_oku() if secim == "cpa" else None)
    if secim == "cpa" and not proxy:
        print("EasyCLIProxyAPI ayarı bulunamadı", file=sys.stderr)
        return 2
    if proxy:
        yeni["proxy"] = {"url": proxy["url"], "key": proxy["key"]}
    yurl = deger("--yerel-url") or (eski.get("yerel") or {}).get("url")
    if yurl and yurl != "yok":
        if not bu_makine(yurl):
            print(f"Yerel model adresi bu makine olmalı (127.0.0.1, localhost ya da [::1]); '{yurl}' değil. Kişisel veri makineden çıkmasın diye yazmıyorum.", file=sys.stderr)
            return 2
        yeni["yerel"] = {"url": yurl}
    yeni["seviyeler"] = {}  # tam eşleme yerine geçer; boş/eksik = Claude yedeği
    for k, v in seviyeler.items():
        adaylar = [x for x in ([v] if isinstance(v, str) else v) if x]  # sıralı: yönlendirici proxy'de ilk bulunanı seçer
        for x in adaylar:
            if claude_mu(x):
                print(f"uyarı: {k} için '{x}' bir Claude modeli; Claude zaten yedektir, listeden çıkarıldı.", file=sys.stderr)
        adaylar = [x for x in adaylar if not claude_mu(x)]
        if adaylar:
            yeni["seviyeler"][k] = adaylar[0] if len(adaylar) == 1 else adaylar
    gorunen = json.loads(json.dumps(yeni))
    if "proxy" in gorunen:
        gorunen["proxy"]["key"] = maskele(gorunen["proxy"]["key"])
    if "--kuru" not in args:
        os.makedirs(os.path.dirname(ayar_yolu()), mode=0o700, exist_ok=True)
        fd, gecici = tempfile.mkstemp(dir=os.path.dirname(ayar_yolu()), prefix=".ayarlar-")  # mkstemp: izin 600
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(yeni, f, ensure_ascii=False, indent=2)
            os.replace(gecici, ayar_yolu())
        except BaseException:
            os.unlink(gecici)
            raise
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
