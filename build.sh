#!/bin/bash
# Builds build/Bluetooth Keyboard A1016.app (universal, ad-hoc signed) and a zip of it.
# Needs the Xcode Command Line Tools: xcode-select --install
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
app="$tmp/Bluetooth Keyboard A1016.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$tmp/AppIcon.iconset" build

for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos13.0" Sources/*.swift -framework IOBluetooth -o "$tmp/$arch"
done
lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$app/Contents/MacOS/BluetoothKeyboardA1016"

for s in 16 32 128 256 512; do
  sips -z $s $s icon/icon.png --out "$tmp/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) icon/icon.png --out "$tmp/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$tmp/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"

cp -X Resources/Info.plist "$app/Contents/"
cp -RX Resources/en.lproj Resources/ru.lproj "$app/Contents/Resources/"
find "$app" -name '._*' -delete
codesign --force --sign - "$app"

rm -rf "build/Bluetooth Keyboard A1016.app" build/Bluetooth-Keyboard-A1016.zip
ditto -c -k --keepParent --norsrc "$app" build/Bluetooth-Keyboard-A1016.zip
ditto "$app" "build/Bluetooth Keyboard A1016.app"
echo "Built build/Bluetooth Keyboard A1016.app"
