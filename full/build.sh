#!/usr/bin/env bash
# Run from the checkout root on macOS after building the upstream native dependencies.
set -euo pipefail
root="$PWD"
source_dir="$root/upstream"
ios="$source_dir/android/src/ios"
mkdir -p build
python3 full/prepare.py "$source_dir"
python3 full/review.py "$source_dir"
flutter pub get
flutter build ios --release --no-codesign --dart-define=PACAI_FULL=true
frameworks="$root/build/ios/iphoneos/Runner.app/Frameworks"
sdk="$(cd "$(dirname "$(command -v flutter)")"/.. && pwd)"
kit="$sdk/bin/cache/artifacts/engine/ios-release/Flutter.xcframework/ios-arm64/Flutter.framework"
test -e "$kit/Headers/Flutter.h"
mkdir -p "$ios/PacaiKit"
ditto "$kit" "$ios/PacaiKit/Flutter.framework"
cd "$ios"
# Keep the native targets, the three extensions and all their original build phases.
xcodebuild build -project Minis.xcodeproj -scheme Minis -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$root/build/Native" \
  -skipPackagePluginValidation -skipMacroValidation \
  MARKETING_VERSION=4.0.0 CURRENT_PROJECT_VERSION=12 \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
  2>&1 | tee "$root/build/native.log" | grep -E 'error:|BUILD |Compiling Pacai|Linking |fatal:|Resolve Package|failed|could not resolve' || {
    grep -E -i 'error:|failed|fatal:|could not resolve' "$root/build/native.log" | tail -60
    exit 1
  }
cd "$root"
app="$root/build/Full/Payload/Minis.app"
mkdir -p "$(dirname "$app")"
ditto build/Native/Build/Products/Release-iphoneos/Minis.app "$app"
cp full/PacaiPet*.png "$app/"
for name in App Flutter; do
  ditto "$frameworks/$name.framework" "$app/Frameworks/$name.framework"
done
otool -L "$app/Minis" | grep 'Flutter.framework/Flutter'
mkdir -p "$app/OpenSource"
cp LICENSE NOTICE "$app/OpenSource/"
cp upstream/NOTICE "$app/OpenSource/nanoMuse-NOTICE"
cp upstream/THIRD_PARTY_NOTICES.md "$app/OpenSource/"
for f in "$app"/PlugIns/*.appex; do /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$f/Info.plist"; done
(cd build/Full && zip -qry ../Pacai-v4.0.0.ipa Payload)
python3 full/verify.py build/Pacai-v4.0.0.ipa
