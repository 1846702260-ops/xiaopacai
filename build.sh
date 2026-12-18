#!/bin/bash
set -euo pipefail
flutter pub get
flutter analyze --no-fatal-infos
flutter build ios --release --no-codesign
mkdir -p build/release/Payload
cp -R build/ios/iphoneos/Runner.app build/release/Payload/
cd build/release
rm -f ../Pacai.ipa
zip -qry ../Pacai.ipa Payload
unzip -tq ../Pacai.ipa
