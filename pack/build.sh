#!/bin/bash
set -euo pipefail

# Build both macOS 13 slices, then sign the single assembled bundle.
root="$(cd "$(dirname "$0")/.." && pwd)"
output_dir="${1:-$root/build}"
cache_dir="${RETIME_MODULE_CACHE:-${SHISU_MODULE_CACHE:-$root/.build/module-cache}}"
if [[ $# -gt 1 ]]; then echo "Usage: $0 [output-directory]" >&2; exit 2; fi
mkdir -p "$output_dir" "$cache_dir"
stage="$(mktemp -d "${TMPDIR:-/tmp}/retime-build.XXXXXXXX")"
install_stage="$(mktemp -d "$output_dir/.retime-install.XXXXXXXX")"
trap 'rm -rf -- "$stage" "$install_stage"' EXIT
bundle="$stage/ReTime.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" "$stage/src" "$stage/icons"
cp "$root"/src/*.swift "$stage/src/"
cp "$root/pack/make_icon.swift" "$stage/make_icon.swift"
install -m 644 "$root/pack/Info.plist" "$bundle/Contents/Info.plist"
/usr/bin/plutil -lint "$bundle/Contents/Info.plist"
min_os="$(/usr/bin/plutil -extract LSMinimumSystemVersion raw "$bundle/Contents/Info.plist")"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    echo "Compiling $arch (macOS $min_os)"
    xcrun swiftc -swift-version 5 -parse-as-library -O -module-name ReTime -sdk "$sdk" \
        -target "$arch-apple-macos$min_os" -module-cache-path "$cache_dir" \
        "$stage"/src/*.swift -o "$stage/ReTime-$arch"
done
xcrun lipo -create "$stage/ReTime-arm64" "$stage/ReTime-x86_64" -output "$bundle/Contents/MacOS/ReTime"
xcrun swift -sdk "$sdk" -module-cache-path "$cache_dir" "$stage/make_icon.swift" "$stage/icons"
install -m 644 "$root/LICENSE" "$bundle/Contents/Resources/LICENSE.txt"
for resource in ReTime.icns ReTimeMark.pdf; do
    install -m 644 "$stage/icons/$resource" "$bundle/Contents/Resources/$resource"
done
sign_identity="${RETIME_SIGN_IDENTITY:-${SHISU_SIGN_IDENTITY:--}}"
sign_keychain="${RETIME_SIGN_KEYCHAIN:-${SHISU_SIGN_KEYCHAIN:-}}"
if [[ "$sign_identity" != "-" ]]; then
    sign_args=(--force --options runtime --timestamp --sign "$sign_identity")
    if [[ -n "$sign_keychain" ]]; then sign_args+=(--keychain "$sign_keychain"); fi
    /usr/bin/codesign "${sign_args[@]}" "$bundle"
else
    /usr/bin/codesign --force --sign - --timestamp=none "$bundle"
fi
/usr/bin/codesign --verify --strict --all-architectures "$bundle"
# Sign on the local temporary volume. File Provider may attach Finder metadata
# to an app directory as soon as it appears in a synced output folder.
/usr/bin/ditto --norsrc --noextattr "$bundle" "$install_stage/ReTime.app"
/usr/bin/codesign --verify --all-architectures "$install_stage/ReTime.app"
xcrun swift -sdk "$sdk" -module-cache-path "$cache_dir" "$root/scripts/install-build.swift" "$install_stage/ReTime.app" "$output_dir/ReTime.app"
echo "Built $output_dir/ReTime.app"
