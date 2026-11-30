#!/bin/sh
# ekip rol ajanlarının Write/Edit kancası (PreToolUse): yazmaya yalnız projenin .claude/ekip/raporlar/ klasöründe izin verir.
# Girdi: stdin'de PreToolUse JSON'u. Çıkış 2 = reddet (stderr ajana gider). Python/jq gerekmez.
yol=$(sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
case "$yol" in
  *..*) ;;  # yol geçişi (../) reddedilir
  .claude/ekip/raporlar/?*) exit 0 ;;
  /*) [ -n "${CLAUDE_PROJECT_DIR:-}" ] && case "$yol" in "${CLAUDE_PROJECT_DIR%/}"/.claude/ekip/raporlar/?*) exit 0 ;; esac ;;
esac
echo "Yazma yalnız .claude/ekip/raporlar/ altına." >&2
exit 2
