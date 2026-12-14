#!/bin/zsh
set -euo pipefail

cd "${0:A:h}"
destination="${1:-$PWD/.build}"
build_dir="$PWD/.build/app"
mkdir -p "$build_dir"
target="$(uname -m)-apple-macos14.0"

swiftc -target "$target" -swift-version 6 -O -parse-as-library \
    -module-name PandocCore -emit-library -static -emit-module \
    -emit-module-path "$build_dir/PandocCore.swiftmodule" \
    -o "$build_dir/libPandocCore.a" Sources/PandocCore/*.swift

mkdir -p "$destination"
destination="${destination:A}"
swiftc -target "$target" -swift-version 6 -O -parse-as-library \
    -module-name PandocDesk -I "$build_dir" -L "$build_dir" -lPandocCore \
    -o "$build_dir/PandocDesk" Sources/PandocDesk/*.swift

app="$destination/Pandoc Desk.app"
icon_source="$PWD/Resources/PandocDesk.png"
iconset="$build_dir/PandocDesk.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    /usr/bin/sips -z "$size" "$size" "$icon_source" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    /usr/bin/sips -z "$retina" "$retina" "$icon_source" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$iconset" -o "$build_dir/PandocDesk.icns"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$build_dir/PandocDesk" "$app/Contents/MacOS/PandocDesk"
install -m 644 Info.plist "$app/Contents/Info.plist"
install -m 644 "$build_dir/PandocDesk.icns" "$app/Contents/Resources/PandocDesk.icns"
/usr/bin/codesign --force --sign - "$app"
print -r -- "$app"
