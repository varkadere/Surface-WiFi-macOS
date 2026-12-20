#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
build="$root/build"
mkdir -p "$build"
stage=$(mktemp -d "$build/run.XXXXXX")
src="$stage/MarvellW8897"
git clone -q --no-checkout https://github.com/samjay22/MarvellW8897.git "$src"
git -C "$src" checkout -q --detach 18c4ea50b2f759e08668e491bc1dc0b44eb89007
git -C "$src" submodule update --init --recursive
git -C "$src" apply "$root/patches/marvell.patch"
git -C "$src/nxp-mwifiex" apply "$root/patches/nxp-mwifiex.patch"
cd "$src"
xcodebuild -project MarvellW8897.xcodeproj -scheme MarvellW8897Kext -configuration Release \
  -derivedDataPath "$stage/xcode" ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO MACOSX_DEPLOYMENT_TARGET=12.0 CODE_SIGNING_ALLOWED=NO build
out="$stage/package"
app="$out/Surface Wi-Fi.app"
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res"
cp "$root/App/Surface.icns" "$res/"
cp "$root/App/Info.plist" "$app/Contents/"
cp "$root/App/marvell_recovery_connect.sh" "$res/"
target=x86_64-apple-macos12.0
xcrun clang++ -target "$target" -std=c++17 local-test/marvell_fwupload.cpp Contents/MacOS/MarvellW8897FirmwareProtocol.cpp \
  -framework IOKit -framework CoreFoundation -o "$res/marvell_fwupload"
xcrun clang -target "$target" -c "$root/App/JoinBridge.c" -o "$stage/JoinBridge.o"
xcrun swiftc -module-cache-path "$build/ModuleCache" -target "$target" -import-objc-header "$root/App/JoinBridge.h" \
  "$root"/App/*.swift "$stage/JoinBridge.o" -framework Security -o "$app/Contents/MacOS/SurfaceWiFi"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
ditto "$stage/xcode/Build/Products/Release/MarvellW8897Kext.kext" "$out/MarvellW8897Kext.kext"
cp -R "$root/licenses" "$root/README.md" "$out/"
xcrun clang++ -std=c++17 tests/firmware_protocol_test.cpp Contents/MacOS/MarvellW8897FirmwareProtocol.cpp -o "$stage/test"
"$stage/test" firmware/pcie8897_uapsta.bin
ditto -c -k "$out" "$stage/Surface-WiFi.zip"
unzip -tq "$stage/Surface-WiFi.zip"
mv "$stage/Surface-WiFi.zip" "$build/Surface-WiFi.zip"
echo "Built $build/Surface-WiFi.zip"
