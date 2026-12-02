#!/bin/sh
# sablon-kontrol.py ve yaz-siniri.sh için küçük test: her bozuk örnek 1 (ya da 2), doğru örnekler 0 döndürmeli.
set -u
export PYTHONDONTWRITEBYTECODE=1  # testler eklenti klasörüne __pycache__ yazmasın
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
hata=0
KANCA="hooks:
  PreToolUse:
    - matcher: \"Write|Edit\"
      hooks:
        - type: command
          command: 'sh \"\$CLAUDE_PROJECT_DIR/.claude/ekip/yaz-siniri.sh\" || exit 2'"

# sablon <klasör> <dosya-rolü> <name> <açıklama-adı> <model> <seviye> <şablon-rolü> <tools> <kanca> [ek gövde]
sablon() {
  mkdir -p "$T/$1"
  {
    printf -- '---\nname: %s\ndescription: %s — örnek rol. Kod yazmaz.\ntools: %s\nmodel: %s\n' "$3" "$4" "$8" "$5"
    [ -n "$9" ] && printf '%s\n' "$9"
    printf -- '---\nSeviye: %s\nŞablon: ekip/%s@0.1.0\n\nAdın **%s**.\n%s\n' "$6" "$7" "$4" "${10:-}"
  } > "$T/$1/$2.md"
}
bekle() { # <klasör> <beklenen çıkış> <çıktıda geçmesi gereken metin>
  cikti=$(python3 scripts/sablon-kontrol.py "$T/$1" 2>&1); kod=$?
  if [ "$kod" -ne "$2" ]; then echo "FAIL [$1]: çıkış $kod (beklenen $2): $cikti"; hata=1; return; fi
  if [ -n "$3" ]; then
    echo "$cikti" | grep -q -- "$3" || { echo "FAIL [$1]: çıktıda '$3' yok: $cikti"; hata=1; }
  elif [ -n "$cikti" ]; then echo "FAIL [$1]: çıktı boş olmalı: $cikti"; hata=1; fi
}

# Doğru örnekler
sablon dogru guvenlik guvenlik Bora opus ekip-ust guvenlik "Read, Grep" ""
sablon dogru qa qa Ada sonnet ekip-orta qa "Read, Write" "$KANCA"
sablon dogru yerel yerel Ocak ekip-yerel ekip-yerel yerel "Read, Write" "$KANCA"
bekle dogru 0 ""

# Bozuk örnekler (her biri tek kural)
sablon b-ad guvenlik guvenlik Kaan opus ekip-ust guvenlik "Read" ""
bekle b-ad 1 "Bora"
sablon b-model guvenlik guvenlik Bora claude-opus-5-5 ekip-ust guvenlik "Read" ""
bekle b-model 1 "model"
sablon b-seviye qa qa Ada opus ekip-ust qa "Read" ""
bekle b-seviye 1 "ekip-orta"
sablon b-sablon qa qa Ada sonnet ekip-orta pm "Read" ""
bekle b-sablon 1 "Şablon"
sablon b-kanca qa qa Ada sonnet ekip-orta qa "Read, Write" "hooks:
  PreToolUse:
    - matcher: \"Write|Edit\"
      hooks:
        - type: command
          command: \"\\\"\$CLAUDE_PROJECT_DIR\\\"/.claude/ekip/yaz-siniri.sh\""
bekle b-kanca 1 "kanca"
sablon b-yerel yerel yerel Ocak haiku ekip-yerel yerel "Read" ""
bekle b-yerel 1 "ekip-yerel"
sablon b-surum qa qa Ada sonnet ekip-orta qa "Read" "" "Yerel model qwen ile çalışır."
bekle b-surum 1 "sürüm"
sablon b-surum2 qa qa Ada sonnet ekip-orta qa "Read" "" "Model sonnet-4 olsun."
bekle b-surum2 1 "sürüm"

# Proje kipi (--proje <kök>): yalnız "Şablon: ekip/" satırı olan ajanlar denetlenir; rol Şablon satırından; yaz-siniri.sh gerekir.
bekle_proje() { # <kök> <beklenen çıkış> <çıktıda geçmesi gereken metin>
  cikti=$(python3 scripts/sablon-kontrol.py --proje "$T/$1" 2>&1); kod=$?
  if [ "$kod" -ne "$2" ]; then echo "FAIL [$1]: çıkış $kod (beklenen $2): $cikti"; hata=1; return; fi
  if [ -n "$3" ]; then
    echo "$cikti" | grep -q -- "$3" || { echo "FAIL [$1]: çıktıda '$3' yok: $cikti"; hata=1; }
  elif [ -n "$cikti" ]; then echo "FAIL [$1]: çıktı boş olmalı: $cikti"; hata=1; fi
}
proje() { # <kök> <betik: x | -x | yok>
  sablon "$1/.claude/agents" lunera-pm lunera-pm Ece sonnet ekip-orta pm "Read, Write" "$KANCA"
  printf -- '---\nname: kod-yazar\ndescription: ekip dışı ajan\ntools: Read\nmodel: claude-x-1\n---\nSerbest metin.\n' > "$T/$1/.claude/agents/kod-yazar.md"
  [ "$2" = yok ] && return
  mkdir -p "$T/$1/.claude/ekip"; cp sablonlar/yaz-siniri.sh "$T/$1/.claude/ekip/"; chmod "$2" "$T/$1/.claude/ekip/yaz-siniri.sh"
}
proje p-dogru +x
bekle_proje p-dogru 0 ""
proje p-betikyok yok
bekle_proje p-betikyok 1 "yaz-siniri.sh"
proje p-calismaz -x
bekle_proje p-calismaz 1 "yaz-siniri.sh"
sablon p-yanlis/.claude/agents lunera-pm lunera-pm Kaan sonnet ekip-orta pm "Read" ""
mkdir -p "$T/p-yanlis/.claude/ekip"; cp sablonlar/yaz-siniri.sh "$T/p-yanlis/.claude/ekip/"; chmod +x "$T/p-yanlis/.claude/ekip/yaz-siniri.sh"
bekle_proje p-yanlis 1 "Ece"

# yaz-siniri.sh
Y=sablonlar/yaz-siniri.sh
yaz() { # <yol> <beklenen>
  printf '{"tool_input":{"file_path":"%s"}}' "$1" | CLAUDE_PROJECT_DIR=/p/proje sh "$Y" 2>/dev/null; k=$?
  [ "$k" -eq "$2" ] || { echo "FAIL yaz-siniri: $1 -> $k (beklenen $2)"; hata=1; }
}
yaz src/a.go 2
yaz .claude/ekip/raporlar/x.md 0
yaz /p/proje/.claude/ekip/raporlar/x.md 0
yaz /tmp/x/.claude/ekip/raporlar/a 2
yaz .claude/ekip/raporlar/../../a.go 2
yaz /p/proje/.claude/ekip/raporlar/../../../etc/a 2
yaz "" 2

# ekip-kur.py: anahtar çıktıda görünmez, ayar dosyası 600, sayım yalnız sayı
K=skills/ekip-kur/ekip-kur.py
H="$T/home"; C="$H/Library/Application Support/com.cpa.gui/cpa-core"; mkdir -p "$C"
printf 'server:\n  host: 127.0.0.1\n  port: 1\naccess:\n  api-keys:\n    - "test-anahtar-123"\n' > "$C/config.yaml"
cikti=$(HOME="$H" python3 "$K" kesif 2>&1) || { echo "FAIL ekip-kur kesif: $cikti"; hata=1; }
echo "$cikti" | grep -q '"kaynak": "cpa"' || { echo "FAIL ekip-kur kesif: cpa bulunamadı: $cikti"; hata=1; }
cikti=$(HOME="$H" python3 "$K" yaz --seviyeler '{"ekip-metin":"m1","ekip-ust":""}' --proxy cpa 2>&1) || { echo "FAIL ekip-kur yaz: $cikti"; hata=1; }
echo "$cikti" | grep -q 'test-anahtar-123' && { echo "FAIL ekip-kur: anahtar çıktıda görünüyor"; hata=1; }
A="$H/.claude/ekip/ayarlar.json"
[ "$(stat -f %Lp "$A" 2>/dev/null || stat -c %a "$A")" = 600 ] || { echo "FAIL ekip-kur: ayar dosyası 600 değil"; hata=1; }
python3 -c 'import json,sys; j=json.load(open(sys.argv[1])); assert j=={"proxy":{"url":"http://127.0.0.1:1","key":"test-anahtar-123"},"seviyeler":{"ekip-metin":"m1"}}, j' "$A" || { echo "FAIL ekip-kur: ayar içeriği"; hata=1; }
HOME="$H" python3 "$K" yaz --seviyeler '{"ekip-x":"m"}' >/dev/null 2>&1 && { echo "FAIL ekip-kur: bilinmeyen seviye kabul edildi"; hata=1; }
# I1: ayar dosyası yokken cpa sessizce alınmaz
H2="$T/home2"; mkdir -p "$H2/Library/Application Support/com.cpa.gui"; cp -R "$H/Library/Application Support/com.cpa.gui/cpa-core" "$H2/Library/Application Support/com.cpa.gui/"
HOME="$H2" python3 "$K" yaz --seviyeler '{}' >/dev/null 2>&1 || { echo "FAIL ekip-kur: --proxy'siz yaz hata verdi"; hata=1; }
python3 -c 'import json,sys; j=json.load(open(sys.argv[1])); assert "proxy" not in j, j' "$H2/.claude/ekip/ayarlar.json" || { echo "FAIL ekip-kur: cpa sessizce yazıldı"; hata=1; }
# bozuk ayar dosyasının üzerine yazılmaz
echo '{bozuk' > "$H2/.claude/ekip/ayarlar.json"
HOME="$H2" python3 "$K" yaz --seviyeler '{}' >/dev/null 2>&1 && { echo "FAIL ekip-kur: bozuk dosyanın üzerine yazdı"; hata=1; }
grep -q '{bozuk' "$H2/.claude/ekip/ayarlar.json" || { echo "FAIL ekip-kur: bozuk dosya değişti"; hata=1; }
# I2: claude*, image, video, ses (tts/voice), embed ve anthropic modelleri önerilmez
python3 -c 'import importlib.util as u,sys; s=u.spec_from_file_location("k",sys.argv[1]); m=u.module_from_spec(s); s.loader.exec_module(m)
g=m.grupla([{"id":"claude-x","owned_by":"openai"},{"id":"a-image-1","owned_by":"google"},{"id":"text-embed-3","owned_by":"openai"},{"id":"z","owned_by":"anthropic"},{"id":"glm-x","owned_by":"zai"},{"id":"gpt-x","owned_by":"openai"},{"id":"grok-imagine-video-1.5","owned_by":"xai"},{"id":"grok-tts","owned_by":"xai"},{"id":"grok-voice-tts-1.0","owned_by":"xai"},{"id":"grok-4.7","owned_by":"xai"}])
assert g=={"zai":["glm-x"],"openai":["gpt-x"],"xai":["grok-4.7"]}, g' "$K" || { echo "FAIL ekip-kur: model süzgeci"; hata=1; }
# Yerel adres yalnız bu makine olabilir (kişisel veri dışarı çıkmasın)
H3="$T/home3"
cikti=$(HOME="$H3" python3 "$K" yaz --seviyeler '{}' --yerel-url http://10.0.0.5:1234 2>&1) && { echo "FAIL ekip-kur: uzak yerel adres kabul edildi"; hata=1; }
echo "$cikti" | grep -q "bu makine" || { echo "FAIL ekip-kur: uzak yerel adres hatası anlaşılır değil: $cikti"; hata=1; }
[ -e "$H3/.claude/ekip/ayarlar.json" ] && { echo "FAIL ekip-kur: uzak yerel adresle dosya yazıldı"; hata=1; }
for u in http://localhost:1234/ http://127.0.0.1:1234 'http://[::1]:1234'; do
  HOME="$H3" python3 "$K" yaz --seviyeler '{}' --yerel-url "$u" >/dev/null 2>&1 || { echo "FAIL ekip-kur: yerel adres reddedildi: $u"; hata=1; }
done
# Claude modeli eşlenmez: uyarılır, seviye boş kalır (tek kural: claude geçen ya da opus/sonnet/haiku)
cikti=$(HOME="$H3" python3 "$K" yaz --seviyeler '{"ekip-metin":"sonnet","ekip-ust":"Claude-Opus-x","ekip-orta":"glm-x"}' 2>&1) || { echo "FAIL ekip-kur: claude eşlemesi hata verdi: $cikti"; hata=1; }
echo "$cikti" | grep -q "uyarı: ekip-metin" || { echo "FAIL ekip-kur: claude eşlemesi uyarılmadı: $cikti"; hata=1; }
python3 -c 'import json,sys; j=json.load(open(sys.argv[1])); assert j["seviyeler"]=={"ekip-orta":"glm-x"}, j' "$H3/.claude/ekip/ayarlar.json" || { echo "FAIL ekip-kur: claude eşlemesi silinmedi"; hata=1; }
# Aday listesi: sıra korunur, Claude ve boş atılır; tek kalan düz metin olur, hiç kalmayan seviye silinir
cikti=$(HOME="$H3" python3 "$K" yaz --seviyeler '{"ekip-metin":["gpt-x","opus","grok-x",""],"ekip-hafif":["flash-x","sonnet"],"ekip-ust":["opus"]}' 2>&1) || { echo "FAIL ekip-kur: aday listesi reddedildi: $cikti"; hata=1; }
python3 -c 'import json,sys; j=json.load(open(sys.argv[1])); assert j["seviyeler"]=={"ekip-metin":["gpt-x","grok-x"],"ekip-hafif":"flash-x"}, j' "$H3/.claude/ekip/ayarlar.json" || { echo "FAIL ekip-kur: aday listesi yanlış yazıldı"; hata=1; }
HOME="$H3" python3 "$K" yaz --seviyeler '{"ekip-metin":["gpt-x",3]}' >/dev/null 2>&1 && { echo "FAIL ekip-kur: metin olmayan aday kabul edildi"; hata=1; }
python3 -c 'import importlib.util as u,sys; s=u.spec_from_file_location("k",sys.argv[1]); m=u.module_from_spec(s); s.loader.exec_module(m)
assert [m.uygun(x) for x in ("opus","Sonnet","eu.Claude-x","glm-x","haiku-like")]==[False,False,False,True,True]' "$K" || { echo "FAIL ekip-kur: uygun() Claude kuralı"; hata=1; }
J="$H/.claude/projects/-p-proje-x"; mkdir -p "$J"
printf '{"input":{"subagent_type":"lunera-pm","prompt":"gizli"}}\n{"input":{"subagent_type":"lunera-pm"}}\n{"input":{"subagent_type":"qa"}}\n' > "$J/a.jsonl"
cikti=$(HOME="$H" python3 "$K" sayim /p/proje.x)
echo "$cikti" | grep -q '"lunera-pm": 2' && echo "$cikti" | grep -q '"qa": 1' || { echo "FAIL ekip-kur sayim: $cikti"; hata=1; }
echo "$cikti" | grep -q gizli && { echo "FAIL ekip-kur sayim: içerik basıldı"; hata=1; }

[ "$hata" -eq 0 ] && echo "PASS: sablon-kontrol"
exit "$hata"
