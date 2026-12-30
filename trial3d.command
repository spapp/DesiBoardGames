#!/bin/zsh
# Ludo in 3D, the trial. Double-click in Finder.
# It checks the code, runs the tests, builds a release app with the 3D trial
# switched on, and puts it on the connected Android phone. The app then plays
# Ludo by itself for about a minute and measures its own speed.
# Keep the phone unlocked, and tap INSTALL if it asks.
# Everything goes to .backup/trial3d.log, the result to .backup/trial3d.status.
cd "${0:A:h}"
export PATH="$HOME/fvm/default/bin:$HOME/flutter/bin:$HOME/Library/Android/sdk/platform-tools:$HOME/Library/Android/sdk/emulator:/opt/homebrew/bin:/usr/local/bin:$PATH"
PKG=com.satyajit.desi_board_games
SNAPS=.backup/trial3d-snaps
mkdir -p $SNAPS
LOG=.backup/trial3d.log
STATUS=.backup/trial3d.status
: > $LOG
say() { echo "$@" | tee -a $LOG; }
stop() { echo "$1" > $STATUS; say "!! Stopped: $1. See $LOG"; exit 1; }
step() { say "\n== $1"; shift; "$@" 2>&1 | tee -a $LOG; return ${pipestatus[1]}; }
echo running > $STATUS

say "== Ludo 3D trial $(date)"
step "Flutter" flutter --version || stop "flutter-missing"
step "Native settings" /usr/bin/python3 tool/native_setup.py || stop "native-setup-failed"
step "Packages" flutter pub get || stop "pub-get-failed"
dart format lib test >> $LOG 2>&1
step "Analyze" flutter analyze --no-fatal-infos || stop "analyze-failed"
PROBLEMS=""
step "Tests" flutter test --exclude-tags shots || PROBLEMS="$PROBLEMS tests"
step "Screens" flutter test --tags shots --update-goldens || PROBLEMS="$PROBLEMS screens"
echo checked > $STATUS

step "Build Android with 3D" flutter build apk --release \
  --dart-define-from-file=dart_defines/prod.json --dart-define=TRIAL_3D=true --dart-define=TRIAL_RUN=$(date +%s) || stop "android-build-failed"
APK=build/app/outputs/flutter-apk/app-release.apk
say "App size: $(( $(stat -f %z $APK) / 1048576 )) MB"

# A real phone first: an emulator says nothing about a phone's speed.
ANDROID=$(adb devices 2>/dev/null | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1; exit}')
KIND=phone
if [[ -z "$ANDROID" ]]; then
  KIND=emulator
  ANDROID=$(adb devices 2>/dev/null | awk '/^emulator-/ && $2=="device" {print $1; exit}')
  if [[ -z "$ANDROID" ]]; then
    say "\n== No Android phone, so starting the Pixel 8 Pro emulator"
    flutter emulators --launch Pixel_8_Pro >> $LOG 2>&1
    for i in {1..90}; do
      ANDROID=$(adb devices | awk '/^emulator-/{print $1; exit}')
      [[ -n "$ANDROID" && "$(adb -s $ANDROID shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]] && break
      sleep 2
    done
  fi
fi
[[ -n "$ANDROID" ]] || stop "no-android-device"
prop() { adb -s $ANDROID shell getprop $1 | tr -d '\r'; }
say "\nDevice ($KIND): $(prop ro.product.manufacturer) $(prop ro.product.model), Android $(prop ro.build.version.release), chip $(prop ro.board.platform)"
say "Memory: $(adb -s $ANDROID shell head -1 /proc/meminfo | tr -d '\r')"

say "\n>> TAP INSTALL ON THE PHONE IF IT ASKS"
step "Install" adb -s $ANDROID install -r $APK || stop "install-failed"
adb -s $ANDROID shell input keyevent KEYCODE_WAKEUP
adb -s $ANDROID shell wm dismiss-keyguard
adb -s $ANDROID logcat -c
adb -s $ANDROID shell am force-stop $PKG
adb -s $ANDROID shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >> $LOG 2>&1
snap() { adb -s $ANDROID exec-out screencap -p > $SNAPS/$1.png; }

say "\n== The phone is testing itself. Please do not touch it for a minute and a half."
for i in {1..75}; do
  sleep 2
  (( i % 6 == 0 && i <= 36 )) && snap "play-$(( i * 2 ))s"
  [[ $i == 20 ]] && adb -s $ANDROID shell dumpsys meminfo $PKG | grep -E "TOTAL|Graphics" >> $LOG 2>&1
  adb -s $ANDROID logcat -d -s flutter | grep -q "TRIAL3D done" && break
done
sleep 2; snap result
step "What the app reported" sh -c "adb -s $ANDROID logcat -d -s flutter AndroidRuntime | tail -150"
if grep -q "TRIAL3D result" $LOG; then
  echo "measured on $KIND${PROBLEMS:+, problems in:$PROBLEMS}" > $STATUS
  say "\n== Result"; grep "TRIAL3D result" $LOG
else
  echo "no-result on $KIND${PROBLEMS:+, problems in:$PROBLEMS}" > $STATUS
  say "\n!! The app gave no speed result. The lines above say why."
fi
say "\n== Done $(date). You can close this window. The app on the phone is the trial: tap 'Play the app', then Ludo."
