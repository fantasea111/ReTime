#!/bin/bash
set -euo pipefail

# Build both macOS 13 slices, then sign the single assembled bundle.
root="$(cd "$(dirname "$0")/.." && pwd)"
output_dir="${1:-$root/build}"
cache_dir="${SHISU_MODULE_CACHE:-$root/.build/module-cache}"
if [[ $# -gt 1 ]]; then echo "Usage: $0 [output-directory]" >&2; exit 2; fi
mkdir -p "$output_dir" "$cache_dir"
stage="$(mktemp -d "${TMPDIR:-/tmp}/shisu-build.XXXXXXXX")"
install_stage="$(mktemp -d "$output_dir/.shisu-install.XXXXXXXX")"
trap 'rm -rf -- "$stage" "$install_stage"' EXIT
bundle="$stage/时溯.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" "$stage/src" "$stage/icons"
cp "$root"/src/*.swift "$stage/src/"
cp "$root/pack/make_icon.swift" "$stage/make_icon.swift"
install -m 644 "$root/pack/Info.plist" "$bundle/Contents/Info.plist"
/usr/bin/plutil -lint "$bundle/Contents/Info.plist"
min_os="$(/usr/bin/plutil -extract LSMinimumSystemVersion raw "$bundle/Contents/Info.plist")"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    echo "Compiling $arch (macOS $min_os)"
    xcrun swiftc -swift-version 5 -parse-as-library -O -module-name Shisu -sdk "$sdk" \
        -target "$arch-apple-macos$min_os" -module-cache-path "$cache_dir" \
        "$stage"/src/*.swift -o "$stage/Shisu-$arch"
done
xcrun lipo -create "$stage/Shisu-arm64" "$stage/Shisu-x86_64" -output "$bundle/Contents/MacOS/Shisu"
xcrun swift -sdk "$sdk" -module-cache-path "$cache_dir" "$stage/make_icon.swift" "$stage/icons"
install -m 644 "$root/LICENSE" "$bundle/Contents/Resources/LICENSE.txt"
for resource in Shisu.icns ShisuMark.pdf; do
    install -m 644 "$stage/icons/$resource" "$bundle/Contents/Resources/$resource"
done
if [[ -n "${SHISU_SIGN_IDENTITY:-}" && "$SHISU_SIGN_IDENTITY" != "-" ]]; then
    sign_args=(--force --options runtime --timestamp --sign "$SHISU_SIGN_IDENTITY")
    if [[ -n "${SHISU_SIGN_KEYCHAIN:-}" ]]; then sign_args+=(--keychain "$SHISU_SIGN_KEYCHAIN"); fi
    /usr/bin/codesign "${sign_args[@]}" "$bundle"
else
    /usr/bin/codesign --force --sign - --timestamp=none "$bundle"
fi
/usr/bin/codesign --verify --strict --all-architectures "$bundle"
# Sign on the local temporary volume. File Provider may attach Finder metadata
# to an app directory as soon as it appears in a synced output folder.
/usr/bin/ditto --norsrc --noextattr "$bundle" "$install_stage/时溯.app"
/usr/bin/codesign --verify --all-architectures "$install_stage/时溯.app"
xcrun swift -sdk "$sdk" -module-cache-path "$cache_dir" "$root/scripts/install-build.swift" "$install_stage/时溯.app" "$output_dir/时溯.app"
echo "Built $output_dir/时溯.app"
