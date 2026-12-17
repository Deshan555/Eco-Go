#!/bin/sh
# Regenerates the notification icon from assets/src/*.svg, then every launcher icon and splash logo.
#   sh tool/build_assets.sh        (needs rsvg-convert: brew install librsvg)
set -eu
cd "$(dirname "$0")/.."
SRC=assets/src
OUT=assets/generated
RES=android/app/src/main/res
mkdir -p "$OUT"

render() { rsvg-convert -w "$2" -h "$2" "$SRC/$1.svg" -o "$3"; }

# Reference raster of the notification icon (the launcher icon's come from build_launcher_icon.sh).
render notification-icon 96 "$OUT/notification-icon.png"

# Android: notification icon. Every launcher icon and splash logo, Android and iOS, comes from
# assets/launcher/eco_track_*.png (see the end of this script).
for d in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  name=${d%%:*}; k=${d##*:}
  px() { echo "$1 * $k / 1" | bc; }
  mkdir -p "$RES/mipmap-$name" "$RES/drawable-$name"
  render notification-icon "$(px 24)" "$RES/drawable-$name/ic_stat_truck.png"
done

sh tool/build_launcher_icon.sh

echo "Assets regenerated."
