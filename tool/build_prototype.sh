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
set -eu
cd "$(dirname "$0")/.."
flutter build apk --release \
  --dart-define=TILE_URL='https://tile.openstreetmap.org/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_STREETS='https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_OUTDOORS='https://tile.opentopomap.org/{z}/{x}/{y}.png' \
  --dart-define=TILE_URL_SATELLITE='https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}' \
  "$@"
version=$(sed -n 's/^version: *\([^+]*\).*/\1/p' pubspec.yaml)
mkdir -p build/prototype
cp build/app/outputs/flutter-apk/app-release.apk "build/prototype/CMC-EcoTrack-$version-prototype.apk"
echo "build/prototype/CMC-EcoTrack-$version-prototype.apk"
