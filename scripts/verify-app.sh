#!/bin/bash
set -euo pipefail
if [[ $# -ne 1 ]]; then echo "Usage: $0 app-bundle" >&2; exit 2; fi
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$1"
plist="$app/Contents/Info.plist"
resources="$app/Contents/Resources"
binary="$app/Contents/MacOS/ReTime"
/usr/bin/plutil -lint "$plist"
check_value() {
    local actual
    actual="$(/usr/bin/plutil -extract "$1" raw "$plist")"
    [[ "$actual" == "$2" ]] || { echo "$1: expected $2, got $actual" >&2; exit 1; }
}
check_value CFBundleIdentifier com.qishi.desktopreminders
check_value CFBundleName ReTime
check_value CFBundleDisplayName ReTime
check_value CFBundleExecutable ReTime
check_value CFBundleIconFile ReTime.icns
check_value CFBundleShortVersionString "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$root/pack/Info.plist")"
check_value CFBundleVersion "$(/usr/bin/plutil -extract CFBundleVersion raw "$root/pack/Info.plist")"
check_value CFBundlePackageType APPL
check_value LSMinimumSystemVersion 13.0
check_value LSUIElement false
[[ -x "$binary" && -s "$resources/ReTimeMark.pdf" ]]
cmp "$root/LICENSE" "$resources/LICENSE.txt"
[[ "$(head -c 5 "$resources/ReTimeMark.pdf")" == '%PDF-' ]]
xcrun lipo "$binary" -verify_arch arm64 x86_64
read -r -a arches <<< "$(xcrun lipo -archs "$binary")"
[[ "${#arches[@]}" -eq 2 ]]
for arch in arm64 x86_64; do
    min_os="$(xcrun vtool -arch "$arch" -show-build "$binary" | awk '$1 == "minos" {print $2}')"
    [[ "$min_os" == 13.0 || "$min_os" == 13.0.0 ]] || { echo "$arch minimum OS: $min_os" >&2; exit 1; }
done
scratch="$(mktemp -d "${TMPDIR:-/tmp}/retime-verify.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT
/usr/bin/codesign --verify --all-architectures "$app"
strict_app="$app"
if /usr/bin/xattr -p 'com.apple.fileprovider.fpfs#P' "$app" > /dev/null 2>&1 &&
   /usr/bin/xattr -p com.apple.FinderInfo "$app" > /dev/null 2>&1; then
    # File Provider annotates the bundle root in a synced folder. Strictly check
    # a private copy, preserving all other resource forks and extended attributes.
    strict_app="$scratch/ReTime.app"
    /usr/bin/ditto --rsrc --extattr "$app" "$strict_app"
    /usr/bin/xattr -d com.apple.FinderInfo "$strict_app"
fi
/usr/bin/codesign --verify --strict --all-architectures --verbose=2 "$strict_app"
/usr/bin/iconutil --convert iconset --output "$scratch/Icon.iconset" "$resources/ReTime.icns"
for size in 16 32 128 256 512; do
    for scale in 1 2; do
        suffix=""
        if [[ "$scale" == 2 ]]; then suffix=@2x; fi
        path="$scratch/Icon.iconset/icon_${size}x${size}$suffix.png"
        expected="$((size * scale))"
        shape="$(/usr/bin/sips -g pixelWidth -g pixelHeight "$path" | awk '/pixelWidth:|pixelHeight:/ {print $2}')"
        [[ "$shape" == "$(printf '%s\n%s' "$expected" "$expected")" ]] || { echo "Invalid icon: $path" >&2; exit 1; }
    done
done
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$plist")"
build="$(/usr/bin/plutil -extract CFBundleVersion raw "$plist")"
echo "Verified ReTime $version ($build): Universal 2, macOS 13+, signed resources and ten icon representations."
