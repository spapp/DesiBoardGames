#!/bin/zsh
# Desi Board Games: set up, check, test, then put the release app on the phones
# that are connected. Double-click in Finder. Same idea as Utsav Calendar's.
# Android (Xiaomi): keep the phone unlocked and tap INSTALL when it asks.
# Everything is written to .backup/verify.log, the result to .backup/verify.status.
cd "${0:A:h}"
export PATH="$HOME/fvm/default/bin:$HOME/flutter/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Library/Android/sdk/emulator:/opt/homebrew/bin:/usr/local/bin:$PATH"
PKG=com.satyajit.desi_board_games
IPHONE="$(cat .backup/iphone_id 2>/dev/null || echo none)"
mkdir -p .backup/snaps
LOG=.backup/verify.log
STATUS=.backup/verify.status
: > $LOG
say() { echo "$@" | tee -a $LOG; }
stop() { echo "$1" > $STATUS; say "!! Stopped: $1. See $LOG"; exit 1; }
# Runs a step, shows and logs it, and returns the step's own exit code.
step() { say "\n== $1"; shift; "$@" 2>&1 | tee -a $LOG; return ${pipestatus[1]}; }
echo running > $STATUS

say "== Desi Board Games $(date)"
step "Flutter" flutter --version || stop "flutter-missing"
if [[ ! -d ios/Runner.xcodeproj || ! -f android/gradlew ]]; then
  step "Create native projects" flutter create --platforms=android,ios --org com.satyajit \
    --project-name desi_board_games --no-pub . || stop "create-failed"
  # The template's sample test does not belong to this app.
  [[ -f test/widget_test.dart ]] && mv test/widget_test.dart .backup/
fi
step "Native settings" /usr/bin/python3 tool/native_setup.py || stop "native-setup-failed"
step "Packages" flutter pub get || stop "pub-get-failed"
dart format lib test >> $LOG 2>&1
step "Analyze" flutter analyze --no-fatal-infos || stop "analyze-failed"
# Problems in these two are noted, and the build still goes ahead.
PROBLEMS=""
step "Tests" flutter test --exclude-tags shots || PROBLEMS="$PROBLEMS tests"
step "Screens" flutter test --tags shots --update-goldens || PROBLEMS="$PROBLEMS screens"
echo checked > $STATUS

step "Build Android" flutter build apk --release --dart-define-from-file=dart_defines/prod.json || stop "android-build-failed"
ANDROID=$(adb devices 2>/dev/null | awk 'NR>1 && $2=="device" {print $1; exit}')
if [[ -z "$ANDROID" ]]; then
  say "\n== No Android phone, so starting the Pixel 8 Pro emulator"
  flutter emulators --launch Pixel_8_Pro >> $LOG 2>&1
  for i in {1..90}; do
    ANDROID=$(adb devices | awk '/^emulator-/{print $1; exit}')
    [[ -n "$ANDROID" && "$(adb -s $ANDROID shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]] && break
    sleep 2
  done
fi
# Screenshot, and a tap given in thousandths of the screen's width and height.
shot() { sleep ${2:-2}; adb -s $ANDROID exec-out screencap -p > .backup/snaps/$1.png; }
touch_at() { adb -s $ANDROID shell input tap $(( W * $1 / 1000 )) $(( H * $2 / 1000 )); }
if [[ -n "$ANDROID" ]]; then
  say "\n>> TAP INSTALL ON THE ANDROID PHONE"
  if step "Install Android" adb -s $ANDROID install -r build/app/outputs/flutter-apk/app-release.apk; then
    adb -s $ANDROID shell input keyevent KEYCODE_WAKEUP
    adb -s $ANDROID shell wm dismiss-keyguard
    adb -s $ANDROID logcat -c
    adb -s $ANDROID shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $LOG 2>&1
    SIZE=$(adb -s $ANDROID shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+')
    W=${SIZE%x*}; H=${SIZE#*x}
    shot 1-open 8
    touch_at 500 925; shot 2-home      # Continue, on a first launch
    touch_at 500 640; shot 3-setup     # Play
    touch_at 500 925; shot 4-game      # Start
    touch_at 190 660; shot 5-moved 4   # a goat near the lower left
    APP_PID=$(adb -s $ANDROID shell pidof $PKG)
    say "Android process: $APP_PID"
    adb -s $ANDROID logcat -d -s flutter AndroidRuntime >> $LOG 2>&1
    if [[ -n "$APP_PID" ]]; then
      echo android-running > $STATUS
    else
      say "!! The Android app is not running: it crashed. See the lines above."
      PROBLEMS="$PROBLEMS android-crash"
    fi
  else
    say "!! Android install did not finish"
  fi
else
  say "\n!! No Android phone connected"
fi

if step "Build iPhone" flutter build ios --release --dart-define-from-file=dart_defines/prod.json; then
  if step "Install iPhone" flutter install -d $IPHONE --release; then
    step "Open iPhone" xcrun devicectl device process launch --terminate-existing --device $IPHONE com.satyajit.desiBoardGames
  fi
  say "iPhone step finished"
else
  say "!! iPhone build failed (usually signing). Trying the iPhone simulator instead."
  if step "Build iPhone simulator" flutter build ios --simulator --debug --dart-define-from-file=dart_defines/prod.json; then
    SIM=$(xcrun simctl list devices available | grep -E "iPhone [0-9]+ Pro \(" | grep -oE '[0-9A-F-]{36}' | head -1)
    xcrun simctl boot $SIM >> $LOG 2>&1; xcrun simctl bootstatus $SIM >> $LOG 2>&1
    step "Install on simulator" xcrun simctl install $SIM build/ios/iphonesimulator/Runner.app
    step "Open on simulator" xcrun simctl launch $SIM com.satyajit.desiBoardGames.dev
    sleep 10; xcrun simctl io $SIM screenshot .backup/snaps/iphone.png >> $LOG 2>&1
  else
    PROBLEMS="$PROBLEMS iphone"
  fi
fi
echo "finished${PROBLEMS:+ with problems in:$PROBLEMS}" > $STATUS
say "\n== Done $(date). You can close this window."
