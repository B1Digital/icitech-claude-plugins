#!/bin/zsh
# App Store Connect'te uygulama kaydı açar (API anahtarıyla açılamıyor, Apple ID gerekir).
#   produce.sh <bundle_id> "<Mağaza adı, en fazla 30 karakter>"
# Apple ID, team id ve itc team id yerel ayar dosyasından okunur (bkz. config.rb).
# Apple ID oturumu düşmüşse 2FA kodu sorar; kullanıcının görebileceği bir
# terminal sekmesinde çalıştırılmalı.
set -e
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 FASTLANE_SKIP_UPDATE_CHECK=1
BID="$1"; NAME="$2"
[[ -n "$BID" && -n "$NAME" ]] || { echo "kullanım: produce.sh <bundle_id> \"<ad>\""; exit 1; }
CFG="${ICI_TF_CONFIG:-$HOME/.fastlane/ici_testflight.json}"
[[ -f "$CFG" ]] || { echo "Yerel ayar dosyası yok: $CFG"; exit 1; }
get() { plutil -extract "$1" raw -o - "$CFG" 2>/dev/null; }
APPLE_ID="${ICI_APPLE_ID:-$(get apple_id)}"
TEAM="${ICI_TEAM_ID:-$(get team_id)}"
ITC_TEAM="${ICI_ITC_TEAM_ID:-$(get itc_team_id)}"
[[ -n "$APPLE_ID" && -n "$TEAM" && -n "$ITC_TEAM" ]] || { echo "$CFG içinde apple_id/team_id/itc_team_id eksik"; exit 1; }

cd "${TMPDIR:-/tmp}"
fastlane produce \
  --username "$APPLE_ID" \
  --app_identifier "$BID" \
  --app_name "$NAME" \
  --sku "$BID" \
  --language "en-US" \
  --team_id "$TEAM" \
  --itc_team_id "$ITC_TEAM" \
  --skip_devcenter \
  && echo "ICI_PRODUCE_OK $BID" || { echo "ICI_PRODUCE_FAIL $BID"; exit 1; }
