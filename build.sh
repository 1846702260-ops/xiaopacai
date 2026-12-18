#!/bin/bash
set -eu
app=build/Payload/Pacai.app
mkdir -p "$app"
cp -R Web Info.plist Icon*.png "$app/"
libs=(-framework Foundation -framework UIKit -framework WebKit -framework AVFoundation -framework Speech -framework Security -framework CoreFoundation -framework CoreGraphics)
if [[ $(uname) == Darwin ]]; then
 xcrun --sdk iphoneos clang -target arm64-apple-ios16.0 -fobjc-arc -Os main.m "${libs[@]}" -o "$app/Pacai"
else
 : "${SDK:?set SDK to iPhoneOS16.5.sdk}"
 clang-19 -target arm64-apple-ios16.0 -isysroot "$SDK" -fobjc-arc -Os -c main.m -o build/main.o
 ld64.lld-19 -arch arm64 -platform_version ios 16.0 16.5 -syslibroot "$SDK" -lSystem -lobjc "${libs[@]}" build/main.o -o "$app/Pacai"
fi
cd build
chmod -R a+rX Payload
chmod 755 Payload/Pacai.app/Pacai
rm -f Pacai.ipa
zip -qr Pacai.ipa Payload
