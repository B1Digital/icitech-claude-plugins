#!/bin/sh
# sablon-kontrol.py ve yaz-siniri.sh için küçük test: her bozuk örnek 1 (ya da 2), doğru örnekler 0 döndürmeli.
set -u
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

[ "$hata" -eq 0 ] && echo "PASS: sablon-kontrol"
exit "$hata"
