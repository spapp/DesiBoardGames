#!/bin/zsh
# Ludo in 3D on the connected iPhone. Double-click in Finder.
# Builds a release app with the 3D trial switched on, installs it and opens it.
# The app then plays Ludo by itself for about a minute and measures its speed.
# Keep the iPhone unlocked, connected by cable, with Developer Mode on.
# Everything goes to .backup/trial3d-iphone.log, the result to
# .backup/trial3d-iphone.status.
cd "${0:A:h}"
export PATH="$HOME/fvm/default/bin:$HOME/flutter/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
BUNDLE=com.satyajit.desiBoardGames
LOG=.backup/trial3d-iphone.log
STATUS=.backup/trial3d-iphone.status
OUT=.backup/trial3d-iphone.txt
mkdir -p .backup
: > $LOG; : > $OUT
say() { echo "$@" | tee -a $LOG; }
stop() { echo "$1" > $STATUS; say "\n!! Stopped: $1. See $LOG"; exit 1; }
step() { say "\n== $1"; shift; "$@" 2>&1 | tee -a $LOG; return ${pipestatus[1]}; }
echo running > $STATUS

say "== Ludo 3D trial on iPhone $(date)"
step "Connected devices" xcrun devicectl list devices
# Satyajit's own iPhone 14 Plus, and no other phone this Mac knows.
IPHONE="$(cat .backup/iphone_id 2>/dev/null || echo none)"
xcrun devicectl list devices 2>/dev/null | grep "$IPHONE" | grep -v unavailable \
  | grep -qE "connected|available" || IPHONE=""
[[ -n "$IPHONE" ]] || stop "no-iphone-found"
say "Using iPhone $IPHONE"
step "Packages" flutter pub get || stop "pub-get-failed"
dart format lib test >> $LOG 2>&1
step "Analyze" flutter analyze --no-fatal-infos || stop "analyze-failed"
PROBLEMS=""
step "Tests" flutter test --exclude-tags shots || PROBLEMS="$PROBLEMS tests"
step "Screens" flutter test --tags shots --update-goldens || PROBLEMS="$PROBLEMS screens"
step "Build iPhone with 3D" flutter build ios --release \
  --dart-define-from-file=dart_defines/prod.json --dart-define=TRIAL_3D=true --dart-define=TRIAL_RUN=$(date +%s) || {
  say "\nIf the lines above say 'No Account for Team' or 'certificate is invalid':"
  say "open Xcode, then Settings, then Accounts, and sign in with your Apple ID. Then run this again."
  stop "iphone-build-failed"
}
step "Install" xcrun devicectl device install app --device $IPHONE build/ios/iphoneos/Runner.app || stop "iphone-install-failed"
step "Open" xcrun devicectl device process launch --terminate-existing --device $IPHONE $BUNDLE || stop "iphone-open-failed"

say "\n== The iPhone is testing itself. Please keep it unlocked and do not touch it for a minute and a half."
sleep 60
for i in {1..12}; do
  sleep 6
  xcrun devicectl device copy from --device $IPHONE --domain-type appDataContainer \
    --domain-identifier $BUNDLE --source tmp/trial3d.txt --destination $OUT >> $LOG 2>&1
  grep -q "TRIAL3D done" $OUT && break
done
say "\n== What the app reported"; tee -a $LOG < $OUT
if grep -q "TRIAL3D result" $OUT; then
  echo "measured on iphone${PROBLEMS:+, problems in:$PROBLEMS}" > $STATUS
else
  echo "no-result on iphone${PROBLEMS:+, problems in:$PROBLEMS}" > $STATUS
  say "!! No speed result. If the app is open, send Claude a screenshot of it."
fi
say "\n== Done $(date). You can close this window. On the iPhone, close the app and open it again to see the new opening and home page."
