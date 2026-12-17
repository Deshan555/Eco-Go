#!/bin/sh
# Builds every launcher icon and splash logo from the CMC: Eco Track artwork (the pin, the truck
# and the leaves), supplied as two 1024 px layers, used as they are:
#   assets/launcher/eco_track_foreground.png  the artwork, on transparency
#   assets/launcher/eco_track_background.png  the plain white layer behind it
#
#   Android 8+ (adaptive, mipmap-anydpi-v26): the two layers, as drawable-*/eco_track_*.png.
#   Android 7.x and older: mipmap-*/ic_launcher.png (rounded square) and ic_launcher_round.png.
#   Android 12+ splash: drawable-*/eco_track_foreground.png; older: drawable-*/splash.png.
#   iOS: AppIcon.appiconset (opaque, on white) and LaunchImage.imageset.
#   Reference copies for store listings: assets/generated/icon.png and adaptive-*.png.
# The notification icon (ic_stat_truck) stays a one-colour truck: Android draws it as a silhouette.
#
#   sh tool/build_launcher_icon.sh      (needs ImageMagick 7: brew install imagemagick)
set -eu
cd "$(dirname "$0")/.."
SRC=assets/launcher
RES=android/app/src/main/res
IOS=ios/Runner/Assets.xcassets
OUT=assets/generated
FG="$SRC/eco_track_foreground.png"
BG="$SRC/eco_track_background.png"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Adaptive layers are 108 dp; the artwork reaches 431 px from the centre of its 1024 px canvas, so
# drawing that canvas into a 76 dp box keeps it inside the 66 dp safe circle.
LAYER=108
ART=76
LEGACY=48
# The legacy icon shows the artwork as large as the adaptive icon does: 76 dp of a 72 dp view.
LEGACY_ART=51
# Splash logo before Android 12 (drawn at its own size on white). Android 12+ uses
# eco_track_foreground, which the system scales to about the same size.
SPLASH=200

# compose SIZE ART MASK OUT: the artwork's canvas drawn ART px wide on the background layer, cut
# to SIZE px; MASK is square (rounded), round, or none (opaque, for iOS).
compose() {
  size=$1 art=$2 mask=$3 out=$4
  magick "$BG" -resize "${size}x${size}!" \
    \( "$FG" -resize "${art}x${art}" -background none -gravity center -extent "${size}x${size}" \) \
    -composite "$TMP/plate.png"
  case $mask in
    square) r=$(echo "$size * 10.5 / 48" | bc)
            magick "$TMP/plate.png" \( -size "${size}x${size}" xc:none -fill white \
              -draw "roundrectangle 0,0 $((size - 1)),$((size - 1)) $r,$r" \) \
              -compose DstIn -composite "PNG32:$out" ;;
    round)  magick "$TMP/plate.png" \( -size "${size}x${size}" xc:none -fill white \
              -draw "circle $((size / 2)),$((size / 2)) $((size / 2)),0" \) \
              -compose DstIn -composite "PNG32:$out" ;;
    *)      magick "$TMP/plate.png" -alpha remove -alpha off "PNG24:$out" ;;
  esac
}

for d in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  name=${d%%:*}; k=${d##*:}
  px() { echo "$1 * $k / 1" | bc; }
  layer=$(px $LAYER); art=$(px $ART); legacy=$(px $LEGACY); legacy_art=$(px $LEGACY_ART); splash=$(px $SPLASH)
  mkdir -p "$RES/drawable-$name" "$RES/mipmap-$name"

  # The adaptive icon's two layers, kept apart.
  magick "$BG" -resize "${layer}x${layer}!" "PNG32:$RES/drawable-$name/eco_track_background.png"
  magick "$FG" -resize "${art}x${art}" -background none -gravity center \
    -extent "${layer}x${layer}" "PNG32:$RES/drawable-$name/eco_track_foreground.png"

  # Android 7.x and older: square, and a circle for roundIcon.
  compose "$legacy" "$legacy_art" square "$RES/mipmap-$name/ic_launcher.png"
  compose "$legacy" "$legacy_art" round "$RES/mipmap-$name/ic_launcher_round.png"

  # Splash logo before Android 12, on the white splash page.
  magick "$FG" -resize "${splash}x${splash}" "PNG32:$RES/drawable-$name/splash.png"
done

# iOS: the system rounds the corners; the artwork at about 70% of the icon, as on Android.
for i in 20:1 20:2 20:3 29:1 29:2 29:3 40:1 40:2 40:3 60:2 60:3 76:1 76:2 83.5:2 1024:1; do
  pt=${i%%:*}; k=${i##*:}
  size=$(echo "$pt * $k / 1" | bc)
  compose "$size" "$(echo "$size * 1080 / 1024" | bc)" none "$IOS/AppIcon.appiconset/Icon-App-${pt}x${pt}@${k}x.png"
done
# iOS launch screen: the logo in the middle of a white page (LaunchScreen.storyboard), 168 pt.
magick "$FG" -resize 168x168 "PNG32:$IOS/LaunchImage.imageset/LaunchImage.png"
magick "$FG" -resize 336x336 "PNG32:$IOS/LaunchImage.imageset/LaunchImage@2x.png"
magick "$FG" -resize 504x504 "PNG32:$IOS/LaunchImage.imageset/LaunchImage@3x.png"

# Reference copies.
mkdir -p "$OUT"
compose 1024 1080 none "$OUT/icon.png"
cp "$FG" "$OUT/adaptive-foreground.png"
cp "$BG" "$OUT/adaptive-background.png"

echo "Launcher icons and splash logos regenerated."
