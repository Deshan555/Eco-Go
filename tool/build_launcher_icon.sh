#!/bin/sh
# Builds every launcher icon and splash logo from the app's mark, assets/launcher/mark.svg (a pin
# drawn as one open stroke ending in a tick, with a lime dot; supplied 17 Dec 2026), on the
# off-white #F2F1ED of the supplied artwork. Two 1024 px layers are made from it first:
#   foreground  the mark on transparency, its square drawn 862 px wide in the middle
#   background  plain #F2F1ED
#
#   Android 8+ (adaptive, mipmap-anydpi-v26): the two layers, as drawable-*/eco_track_*.png, and a
#     one-colour copy of the mark (eco_track_monochrome) for Android 13+ themed icons.
#   Android 7.x and older: mipmap-*/ic_launcher.png (rounded square) and ic_launcher_round.png.
#   Android 12+ splash: drawable-*/splash_icon.png; older: drawable-*/splash.png. In dark mode
#     (drawable-night-*) the same with the stroke in the dark palette's ink, on values-night splash_bg.
#   iOS: AppIcon.appiconset (opaque, on #F2F1ED) and LaunchImage.imageset.
#   Reference copies for store listings: assets/generated/icon.png and adaptive-*.png.
# The notification icon (ic_stat_mark) is the same mark in white: see tool/build_assets.sh.
#
#   sh tool/build_launcher_icon.sh      (needs ImageMagick 7 and rsvg-convert:
#                                        brew install imagemagick librsvg)
set -eu
cd "$(dirname "$0")/.."
SRC=assets/launcher/mark.svg
RES=android/app/src/main/res
IOS=ios/Runner/Assets.xcassets
OUT=assets/generated
PAPER='#F2F1ED'
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FG="$TMP/foreground.png"
BG="$TMP/background.png"
MONO="$TMP/monochrome.png"

# The mark's square view box holds it within 236 of its 472 units from the centre, so drawn 862 px
# wide the mark reaches at most 431 px from the centre of the 1024 px canvas.
rsvg-convert -w 862 -h 862 "$SRC" -o "$TMP/mark.png"
magick "$TMP/mark.png" -background none -gravity center -extent 1024x1024 "PNG32:$FG"
magick -size 1024x1024 "xc:$PAPER" "PNG24:$BG"
magick "$FG" -fill white -colorize 100 "PNG32:$MONO"
# The dark-mode splash mark: the stroke in the dark palette's ink, the dot as it is.
FG_NIGHT="$TMP/foreground_night.png"
sed 's/currentColor/#EDEDEA/' "$SRC" > "$TMP/mark_night.svg"
rsvg-convert -w 862 -h 862 "$TMP/mark_night.svg" -o "$TMP/mark_night.png"
magick "$TMP/mark_night.png" -background none -gravity center -extent 1024x1024 "PNG32:$FG_NIGHT"

# The mark sits on the icon as in the supplied artwork: its square is 59% of the icon's width.
# Adaptive layers are 108 dp, of which 72 dp show: the 1024 px canvas drawn into a 50 dp box puts
# the square at 42 dp, and the mark well inside the 66 dp safe circle.
LAYER=108
ART=50
LEGACY=48
# The legacy icon shows all 48 dp: the canvas at 34 dp puts the square at 28 dp.
LEGACY_ART=34
# Splash logo before Android 12 (drawn at its own size on white). Android 12+ uses splash_icon, a
# 108 dp layer with the canvas at 76 dp, which the system scales to about the same size, so the
# mark does not change size when the Flutter splash screen takes over.
SPLASH=200
SPLASH_ART=76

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
  layer=$(px $LAYER); art=$(px $ART); legacy=$(px $LEGACY); legacy_art=$(px $LEGACY_ART); splash=$(px $SPLASH); splash_art=$(px $SPLASH_ART)
  mkdir -p "$RES/drawable-$name" "$RES/drawable-night-$name" "$RES/mipmap-$name"

  # The adaptive icon's two layers, kept apart.
  magick "$BG" -resize "${layer}x${layer}!" "PNG32:$RES/drawable-$name/eco_track_background.png"
  magick "$FG" -resize "${art}x${art}" -background none -gravity center \
    -extent "${layer}x${layer}" "PNG32:$RES/drawable-$name/eco_track_foreground.png"
  magick "$MONO" -resize "${art}x${art}" -background none -gravity center \
    -extent "${layer}x${layer}" "PNG32:$RES/drawable-$name/eco_track_monochrome.png"

  # Android 7.x and older: square, and a circle for roundIcon.
  compose "$legacy" "$legacy_art" square "$RES/mipmap-$name/ic_launcher.png"
  compose "$legacy" "$legacy_art" round "$RES/mipmap-$name/ic_launcher_round.png"

  # Android 12+ splash icon.
  magick "$FG" -resize "${splash_art}x${splash_art}" -background none -gravity center \
    -extent "${layer}x${layer}" "PNG32:$RES/drawable-$name/splash_icon.png"

  magick "$FG_NIGHT" -resize "${splash_art}x${splash_art}" -background none -gravity center \
    -extent "${layer}x${layer}" "PNG32:$RES/drawable-night-$name/splash_icon.png"
  magick "$FG_NIGHT" -resize "${splash}x${splash}" "PNG32:$RES/drawable-night-$name/splash.png"

  # Splash logo before Android 12, on the white splash page.
  magick "$FG" -resize "${splash}x${splash}" "PNG32:$RES/drawable-$name/splash.png"
done

# iOS: the system rounds the corners; the canvas at 70% of the icon puts the square at 59%.
for i in 20:1 20:2 20:3 29:1 29:2 29:3 40:1 40:2 40:3 60:2 60:3 76:1 76:2 83.5:2 1024:1; do
  pt=${i%%:*}; k=${i##*:}
  size=$(echo "$pt * $k / 1" | bc)
  compose "$size" "$(echo "$size * 717 / 1024" | bc)" none "$IOS/AppIcon.appiconset/Icon-App-${pt}x${pt}@${k}x.png"
done
# iOS launch screen: the mark in the middle of a white page (LaunchScreen.storyboard), 168 pt.
magick "$FG" -resize 168x168 "PNG32:$IOS/LaunchImage.imageset/LaunchImage.png"
magick "$FG" -resize 336x336 "PNG32:$IOS/LaunchImage.imageset/LaunchImage@2x.png"
magick "$FG" -resize 504x504 "PNG32:$IOS/LaunchImage.imageset/LaunchImage@3x.png"

# Reference copies.
mkdir -p "$OUT"
compose 1024 717 none "$OUT/icon.png"
cp "$FG" "$OUT/adaptive-foreground.png"
cp "$BG" "$OUT/adaptive-background.png"
cp "$MONO" "$OUT/adaptive-monochrome.png"

echo "Launcher icons and splash logos regenerated."
