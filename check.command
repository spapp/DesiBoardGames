#!/bin/zsh
# Checks the code and runs every test, without installing. Double-click it.
# Log: .backup/check.log   Result: .backup/check.status
cd "${0:A:h}"
export PATH="$HOME/fvm/default/bin:$HOME/flutter/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Library/Android/sdk/emulator:/opt/homebrew/bin:/usr/local/bin:$PATH"
LOG=.backup/check.log
STATUS=.backup/check.status
SNAPS=.backup/install-snaps
mkdir -p $SNAPS
: > $LOG
say() { echo "$@" | tee -a $LOG; }
stop() { echo "$1" > $STATUS; say "\n!! Stopped: $1. See $LOG"; exit 1; }
step() { say "\n== $1"; shift; "$@" 2>&1 | tee -a $LOG; return ${pipestatus[1]}; }
echo running > $STATUS
DEFINES=(--dart-define-from-file=dart_defines/prod.json --dart-define=TRIAL_3D=true)

say "== Check $(date)"
step "Packages" flutter pub get || stop "pub-get-failed"
dart format lib test >> $LOG 2>&1
step "Analyze" flutter analyze --no-fatal-infos || stop "analyze-failed"
CHECKS="checks passed"
step "Tests" flutter test --exclude-tags shots || CHECKS="tests FAILED"
step "Screens" flutter test --tags shots --update-goldens || CHECKS="$CHECKS, screens FAILED"
echo "$CHECKS" > $STATUS
say "\n== Done $(date): $CHECKS"
