#!/bin/sh
# sablon-kontrol.py için küçük test: bozuk şablon 1, doğru şablon 0 döndürmeli.
set -u
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/bozuk" "$T/dogru"
hata=0

cat > "$T/bozuk/guvenlik.md" <<'MD'
---
name: guvenlik
description: Kaan — güvenlik denetçisi. Kod değiştirmez.
tools: Read, Grep, Glob, Bash
model: claude-opus-5-5
---
Seviye: ekip-ust
Şablon: ekip/guvenlik@0.1.0

Adın **Bora**.
MD

cat > "$T/dogru/guvenlik.md" <<'MD'
---
name: guvenlik
description: Bora — güvenlik denetçisi. Kod değiştirmez.
tools: Read, Grep, Glob, Bash
model: opus
---
Seviye: ekip-ust
Şablon: ekip/guvenlik@0.1.0

Adın **Bora**.
MD

cat > "$T/dogru/qa.md" <<'MD'
---
name: qa
description: Ada — test ve kalite denetçisi. Kod değiştirmez.
tools: Read, Grep, Glob, Write
model: sonnet
hooks:
  PreToolUse:
    - matcher: "Write|Edit"
      hooks:
        - type: command
          command: "\"$CLAUDE_PROJECT_DIR\"/.claude/ekip/yaz-siniri.sh"
---
Seviye: ekip-orta
Şablon: ekip/qa@0.1.0

Adın **Ada**.
MD

cikti=$(python3 scripts/sablon-kontrol.py "$T/bozuk" 2>&1); kod=$?
if [ "$kod" -ne 1 ]; then echo "FAIL: bozuk şablonda çıkış $kod (beklenen 1)"; hata=1; fi
for beklenen in "Bora" "model"; do
  echo "$cikti" | grep -q "$beklenen" || { echo "FAIL: bozuk çıktıda '$beklenen' yok: $cikti"; hata=1; }
done

cikti=$(python3 scripts/sablon-kontrol.py "$T/dogru" 2>&1); kod=$?
if [ "$kod" -ne 0 ] || [ -n "$cikti" ]; then echo "FAIL: doğru şablonda çıkış $kod, çıktı: $cikti"; hata=1; fi

[ "$hata" -eq 0 ] && echo "PASS: sablon-kontrol"
exit "$hata"
