#!/bin/bash
# Screenshots of every screen, light and dark, from a connected Android phone, for the screens
# board. Runs integration_test/screens_test.dart on the phone; whenever it prints SHOT:<name>,
# the phone's screen is saved as <out>/<name>.png. Afterwards, reinstall the app (flutter run or
# flutter install): flutter drive uninstalls it when the test ends, and its data with it.
#
#   tool/screens.sh <device id> <out dir> [--dart-define=ONLY=intro-1,track-sheet] [--dart-define=LANGS=en,si,ta]
set -u
D=$1
OUT=$2
mkdir -p "$OUT"

# Keep the screen on while plugged in, for the length of the run, then put the setting back.
STAY=$(adb -s "$D" shell settings get global stay_on_while_plugged_in | tr -d '\r')
adb -s "$D" shell svc power stayon usb
trap 'adb -s "$D" shell settings put global stay_on_while_plugged_in "$STAY"' EXIT

adb -s "$D" logcat -c
(
  adb -s "$D" logcat -v raw -s flutter:I | while read -r line; do
    case "$line" in
      *SHOTS-DONE*) echo "all shots taken"; exit 0 ;;
      *SHOT:*)
        name=$(printf '%s' "${line##*SHOT:}" | tr -d '\r ')
        adb -s "$D" exec-out screencap -p > "$OUT/$name.png" && echo "shot $name"
        ;;
      *SHADE:*)
        # The notification shade pulled down (the live trip card), then put back.
        name=$(printf '%s' "${line##*SHADE:}" | tr -d '\r ')
        adb -s "$D" shell cmd statusbar expand-notifications
        sleep 2
        adb -s "$D" exec-out screencap -p > "$OUT/$name.png" && echo "shot $name"
        adb -s "$D" shell cmd statusbar collapse
        ;;
      *LOCK:*)
        # The lock screen: the screen off, then woken without unlocking. Last in a run: the phone stays locked.
        name=$(printf '%s' "${line##*LOCK:}" | tr -d '\r ')
        adb -s "$D" shell input keyevent KEYCODE_SLEEP
        sleep 2
        adb -s "$D" shell input keyevent KEYCODE_WAKEUP
        sleep 2
        adb -s "$D" exec-out screencap -p > "$OUT/$name.png" && echo "shot $name"
        ;;
    esac
  done
) &
WATCH=$!

# flutter drive installs the app afresh, so Android would ask for notifications over the first shots.
# Grant the permission as soon as the app is there, before it asks; failures (not installed yet) are fine.
(
  for _ in $(seq 1 2400); do
    adb -s "$D" shell pm grant com.eimsky.dumpster android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
    sleep 0.5
  done
) &
GRANT=$!

flutter drive --driver=test_driver/integration_test.dart --target=integration_test/screens_test.dart -d "$D" "${@:3}"
sleep 3
kill "$WATCH" 2>/dev/null
kill "$GRANT" 2>/dev/null
pkill -f "adb -s $D logcat -v raw" 2>/dev/null
exit 0
