#!/bin/zsh
# projects içindeki eski projeyi yeni teslimle değiştirir.
#   replace_project.sh <eski_proje_kökü> <yeni_teslim_klasörü_veya_kökü>
# - Eski kök Çöp'e taşınır: "<ad> (eski YYYYMMDD-HHMM)". Geri alınabilir.
# - Yeni içerik eski kökün yerine kopyalanır (build/.dart_tool/Pods hariç).
# - Eskiden .git ve fastlane/ korunur; yeni teslimde fastlane/ varsa o kalır.
# - Sonda bir yerel "teslim güncellendi" commit'i atılır (push yok).
set -euo pipefail
OLD="${1:A}"; NEW="${2:A}"
[[ -d "$OLD" && -d "$NEW" ]] || { echo "kullanım: replace_project.sh <eski> <yeni>"; exit 1; }
[[ "$OLD" != "$NEW" ]] || { echo "eski ve yeni aynı klasör"; exit 1; }

STAMP=$(date +%Y%m%d-%H%M)
TRASH="$HOME/.Trash/$(basename "$OLD") (eski $STAMP)"
mv "$OLD" "$TRASH"
mkdir -p "$OLD"
rsync -a --exclude build --exclude .dart_tool --exclude 'ios/Pods' --exclude .git "$NEW/" "$OLD/"

if [[ -d "$TRASH/.git" ]]; then
  cp -R "$TRASH/.git" "$OLD/.git"
elif [[ -d "$NEW/.git" ]]; then
  cp -R "$NEW/.git" "$OLD/.git"
fi
if [[ -d "$TRASH/fastlane" && ! -d "$OLD/fastlane" ]]; then
  cp -R "$TRASH/fastlane" "$OLD/fastlane"
fi

cd "$OLD"
if [[ ! -d .git ]]; then git init -q; fi
git add -A >/dev/null 2>&1 || true
git commit -qm "Teslim güncellendi ($STAMP)" >/dev/null 2>&1 || true
echo "OK eski=Çöp/$(basename "$TRASH") yeni=$OLD"
