#!/bin/zsh
# Ruby betiklerini fastlane'in gem'leriyle ve UTF-8 ile çalıştırır.
#   run.sh asc.rb status com.example.app
set -e
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 FASTLANE_SKIP_UPDATE_CHECK=1
DIR="${0:A:h}"
SCRIPT="$1"; shift
exec ruby -W0 -e 'gem "fastlane"; s = ARGV.shift; load s' "$DIR/$SCRIPT" "$@"
