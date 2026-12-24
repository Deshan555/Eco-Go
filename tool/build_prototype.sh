#!/bin/sh
# Builds the prototype release APK: release mode, signed with the key in android/key.properties if
# there is one (CI, see .github/workflows/android-apk.yml), otherwise the debug key (installs straight onto
# test phones; Google Play needs a release keystore, see docs/IMPLEMENTATION_GUIDE.md section 10).
#
# Map tiles: OpenStreetMap's public server for the standard map, and the same Streets (HOT),
# Outdoors (OpenTopoMap) and Satellite (Esri) servers as debug builds. For a handful of testers
# only: OpenStreetMap's tile usage policy does not allow an app's traffic, so a public or store
# release needs a tile host of its own (TILE_URL). Dark has no free server now (CARTO needs a key),
# so flat dark maps show the standard map.
#
#   sh tool/build_prototype.sh      -> build/prototype/CMC-EcoTrack-<version>-prototype.apk
#   sh tool/build_prototype.sh --build-number=42    (any further flutter build flags; CI passes its run number)
#   sh tool/build_prototype.sh --all    (first argument; the universal APK above, plus a smaller one per
#                                        processor: ...-prototype-arm64-v8a, -armeabi-v7a and -x86_64.apk)
set -eu
cd "$(dirname "$0")/.."
all=
if [ "${1:-}" = --all ]; then all=1; shift; fi
version=$(sed -n 's/^version: *\([^+]*\).*/\1/p' pubspec.yaml)
out="build/prototype/CMC-EcoTrack-$version-prototype"
apks=build/app/outputs/flutter-apk
mkdir -p build/prototype

build() {
  flutter build apk --release \
    --dart-define=TILE_URL='https://tile.openstreetmap.org/{z}/{x}/{y}.png' \
    --dart-define=TILE_URL_STREETS='https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png' \
    --dart-define=TILE_URL_OUTDOORS='https://tile.opentopomap.org/{z}/{x}/{y}.png' \
    --dart-define=TILE_URL_SATELLITE='https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}' \
    "$@"
}

build "$@"
cp "$apks/app-release.apk" "$out.apk"
echo "$out.apk"

if [ -n "$all" ]; then
  # Same version code in every APK, so a phone can move between the universal one and its own.
  build "$@" --split-per-abi -P force-version-code-ignoring-abi=true
  for abi in arm64-v8a armeabi-v7a x86_64; do
    cp "$apks/app-$abi-release.apk" "$out-$abi.apk"
    echo "$out-$abi.apk"
  done
fi
