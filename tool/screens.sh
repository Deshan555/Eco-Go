#!/bin/bash
# Screenshots of every screen, state and popup, light and dark, in every language, for the screens board.
# Builds integration_test/screens_test.dart as an app of its own (com.eimsky.dumpster.shots), so the real app
# on the device and its data are not touched, runs it, and saves each picture it asks for as <out>/<name>.png.
# On a phone, leave it alone and unlocked while it runs. The board's pictures are from a real phone.
#
#   tool/screens.sh <device id> <out dir> [--dart-define=ONLY=intro-1,track-sheet] [--dart-define=LANGS=en,si,ta]
set -u
cd "$(dirname "$0")/.."
D=$1
OUT=$2
APP=com.eimsky.dumpster.shots
ADB=$(command -v adb || echo "$HOME/Library/Android/sdk/platform-tools/adb")
A() { "$ADB" -s "$D" "$@"; }
# Pictures already in <out dir> are not taken again: a run that was cut short goes on from there.
mkdir -p "$OUT"
SKIP=$(cd "$OUT" && ls | sed -n 's/\.png$//p' | paste -sd, -)

# A release build, so the maps are the ones people get (debug builds have a dark tile server of their own).
flutter build apk --release --target-platform android-arm64 -t integration_test/screens_test.dart -P shots=true \
  --dart-define=TILE_URL='https://tile.openstreetmap.org/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_STREETS='https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_OUTDOORS='https://tile.opentopomap.org/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_SATELLITE='https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}' \
  --dart-define=SKIP="$SKIP" "${@:3}" || exit 1
A install -r --user 0 build/app/outputs/flutter-apk/app-release.apk || exit 1
A shell pm clear "$APP" >/dev/null
A shell pm grant "$APP" android.permission.POST_NOTIFICATIONS

# For the length of the run: the screen stays on, no notification drops over a page, and the status bar is
# Android's demo one (full signal and battery, no icons). Everything is put back at the end.
STAY=$(A shell settings get global stay_on_while_plugged_in | tr -d '\r')
HEADS=$(A shell settings get global heads_up_notifications_enabled | tr -d '\r')
# Samsung phones ignore the demo clock: there the clock is hidden, as it is not the time in the app.
ICONS=$(A shell settings get secure icon_blacklist | tr -d '\r')
SAMSUNG=$(A shell getprop ro.product.manufacturer | grep -ic samsung)
DEMO=$(A shell settings get global sysui_demo_allowed | tr -d '\r')
back() { if [ "$2" = null ]; then A shell settings delete global "$1"; else A shell settings put global "$1" "$2"; fi >/dev/null; }
finish() {
  kill "$SERVER" 2>/dev/null
  for _ in $(seq 1 60); do A get-state >/dev/null 2>&1 && break; sleep 2; done # the cable may be out
  if [ "$SAMSUNG" != 0 ]; then
    if [ "$ICONS" = null ]; then A shell settings delete secure icon_blacklist >/dev/null
    else A shell settings put secure icon_blacklist "$ICONS"; fi
  fi
  A shell am broadcast -a com.android.systemui.demo -e command exit >/dev/null
  back stay_on_while_plugged_in "$STAY"
  back heads_up_notifications_enabled "$HEADS"
  back sysui_demo_allowed "$DEMO"
  A reverse --remove tcp:9911
  A uninstall "$APP" >/dev/null
}
python3 tool/screens_capture.py "$ADB" "$D" "$OUT" &
SERVER=$!
trap finish EXIT
A shell svc power stayon true
A shell settings put global heads_up_notifications_enabled 0
A shell settings put global sysui_demo_allowed 1
if [ "$SAMSUNG" != 0 ]; then
  if [ "$ICONS" = null ]; then A shell settings put secure icon_blacklist clock
  else A shell settings put secure icon_blacklist "$ICONS,clock"; fi
fi
for c in "enter" "notifications -e visible false" "battery -e level 100 -e plugged false" \
  "network -e wifi show -e level 4 -e mobile show -e datatype none"; do
  A shell am broadcast -a com.android.systemui.demo -e command $c >/dev/null
done
A reverse tcp:9911 tcp:9911
A logcat -c
A shell am start -n "$APP/com.eimsky.dumpster.MainActivity" >/dev/null

# The run's own words, until it says it is done.
SEEN=$(mktemp)
until grep -q "SHOTS-DONE" "$SEEN"; do
  sleep 5
  A get-state >/dev/null 2>&1 || continue # unplugged: wait for it
  A reverse tcp:9911 tcp:9911 >/dev/null 2>&1 # gone after the cable dropped
  A logcat -d -v raw -s flutter:I | grep -E "SHOT|EXCEPTION|overflowed|Test failed|Some tests failed" >"$SEEN"
  grep -qE "Test failed|Some tests failed" "$SEEN" && break
  [ -n "$(A shell "pidof $APP || echo none" | grep none)" ] && { echo "the app stopped"; break; }
done
sort "$SEEN" | uniq -c
rm -f "$SEEN"
