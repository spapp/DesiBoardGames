#!/bin/zsh
# Checks the app once, then installs it on the connected iPhone and Android
# phone (or the Android emulator when no phone is connected). Double-click it.
# Ludo has its 3D table; the app opens normally, without the speed test.
# Log: .backup/install-both.log   Result: .backup/install-both.status
cd "${0:A:h}"
export PATH="$HOME/fvm/default/bin:$HOME/flutter/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Library/Android/sdk/emulator:/opt/homebrew/bin:/usr/local/bin:$PATH"
LOG=.backup/install-both.log
STATUS=.backup/install-both.status
SNAPS=.backup/install-snaps
mkdir -p $SNAPS
: > $LOG
say() { echo "$@" | tee -a $LOG; }
stop() { echo "$1" > $STATUS; say "\n!! Stopped: $1. See $LOG"; exit 1; }
step() { say "\n== $1"; shift; "$@" 2>&1 | tee -a $LOG; return ${pipestatus[1]}; }
echo running > $STATUS
DEFINES=(--dart-define-from-file=dart_defines/prod.json --dart-define=TRIAL_3D=true)

say "== Install on both $(date)"
step "iPhones" xcrun devicectl list devices
step "Android devices" adb devices -l
step "Packages" flutter pub get || stop "pub-get-failed"
dart format lib test >> $LOG 2>&1
step "Analyze" flutter analyze --no-fatal-infos || stop "analyze-failed"
CHECKS="checks passed"
step "Tests" flutter test --exclude-tags shots || CHECKS="tests FAILED"
step "Screens" flutter test --tags shots --update-goldens || CHECKS="$CHECKS, screens FAILED"
echo "$CHECKS, installing" > $STATUS

iphone() {
  # Satyajit's own iPhone 14 Plus, and no other phone this Mac knows.
  local id="$(cat .backup/iphone_id 2>/dev/null || echo none)"
  xcrun devicectl list devices 2>/dev/null | grep "$id" | grep -v unavailable \
    | grep -qE "connected|available" || { IOS="not connected"; return; }
  step "Build for iPhone" flutter build ios --release $DEFINES || { IOS="build failed"; return; }
  step "Install on iPhone" xcrun devicectl device install app --device $id build/ios/iphoneos/Runner.app || { IOS="install failed"; return; }
  IOS="installed"
  step "Open on iPhone" xcrun devicectl device process launch --terminate-existing --device $id com.satyajit.desiBoardGames || IOS="installed, did not open (is it locked?)"
}

android() {
  local pkg=com.satyajit.desi_board_games kind=phone id
  step "Build for Android" flutter build apk --release $DEFINES || { AND="build failed"; return; }
  id=$(adb devices | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1; exit}')
  if [[ -z "$id" ]]; then
    kind=emulator
    id=$(adb devices | awk '/^emulator-/ && $2=="device" {print $1; exit}')
    if [[ -z "$id" ]]; then
      say "\n== No Android phone, so starting the Pixel 8 Pro emulator"
      flutter emulators --launch Pixel_8_Pro >> $LOG 2>&1
      for i in {1..90}; do
        id=$(adb devices | awk '/^emulator-/ && $2=="device" {print $1; exit}')
        [[ -n "$id" && "$(adb -s $id shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]] && break
        sleep 2
      done
    fi
  fi
  [[ -n "$id" ]] || { AND="no device"; return; }
  say "\nAndroid $kind: $(adb -s $id shell getprop ro.product.model | tr -d '\r')"
  say ">> TAP INSTALL ON THE PHONE IF IT ASKS"
  step "Install on Android" adb -s $id install -r build/app/outputs/flutter-apk/app-release.apk || { AND="install failed on $kind"; return; }
  AND="installed on $kind"
  adb -s $id shell input keyevent KEYCODE_WAKEUP
  adb -s $id shell wm dismiss-keyguard
  adb -s $id logcat -c
  adb -s $id shell am force-stop $pkg
  adb -s $id shell monkey -p $pkg -c android.intent.category.LAUNCHER 1 >> $LOG 2>&1
  sleep 2; adb -s $id exec-out screencap -p > $SNAPS/android-opening.png
  sleep 8; adb -s $id exec-out screencap -p > $SNAPS/android-home.png
  step "Android messages" sh -c "adb -s $id logcat -d -s flutter AndroidRuntime | tail -60"
}

iphone
android
echo "$CHECKS | iPhone: $IOS | Android: $AND" > $STATUS
say "\n== Done $(date)"
say "$(cat $STATUS)"
