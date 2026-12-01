#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || "$2" != *.dmg ]]; then
    echo "Usage: $0 path/to/ReTime.app output.dmg" >&2
    exit 2
fi
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$1"
[[ -d "$app" && ! -L "$app" && "$(basename "$app")" == ReTime.app ]] || {
    echo "Expected a ReTime.app bundle." >&2; exit 2
}
app="$(cd "$app" && pwd -P)"
mkdir -p "$(dirname "$2")"
output_dir="$(cd "$(dirname "$2")" && pwd -P)"
output="$output_dir/$(basename "$2")"
if [[ -e "$output" || -L "$output" ]]; then
    echo "A file already exists at $output. Choose a new path." >&2
    exit 1
fi

stage="$(mktemp -d "${TMPDIR:-/tmp}/retime-dmg.XXXXXXXX")"
mountpoint="$stage/mounted"
publish_dir=""
cleanup() {
    if [[ -d "$mountpoint" && "$(stat -f %d "$mountpoint")" != "$(stat -f %d "$stage")" ]]; then
        /usr/bin/hdiutil detach -quiet "$mountpoint" || /usr/bin/hdiutil detach -quiet -force "$mountpoint" || {
            echo "Could not detach the verification mount at $mountpoint." >&2; exit 1
        }
    fi
    if [[ -n "$publish_dir" ]]; then rm -rf -- "$publish_dir"; fi
    rm -rf -- "$stage"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

payload="$stage/payload"
mkdir -p "$payload" "$mountpoint"
/usr/bin/ditto --rsrc --extattr --noqtn "$app" "$payload/ReTime.app"
# File Provider can annotate synced directories, including the bundle root.
# Leave the signed files and any stapled notarization ticket intact.
if /usr/bin/xattr -p 'com.apple.fileprovider.fpfs#P' "$app" >/dev/null 2>&1 &&
   /usr/bin/xattr -p com.apple.FinderInfo "$payload/ReTime.app" >/dev/null 2>&1; then
    /usr/bin/xattr -d com.apple.FinderInfo "$payload/ReTime.app"
fi
ln -s /Applications "$payload/Applications"
install -m 644 "$root/pack/dmg-layout.dsstore" "$payload/.DS_Store"

image="$stage/ReTime.dmg"
/usr/bin/hdiutil create -format UDZO -fs HFS+ -volname ReTime -srcfolder "$payload" "$image"
/usr/bin/hdiutil verify -quiet "$image"
/usr/bin/hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mountpoint" "$image"
[[ -L "$mountpoint/Applications" && "$(readlink "$mountpoint/Applications")" == /Applications ]]
cmp "$root/pack/dmg-layout.dsstore" "$mountpoint/.DS_Store"
"$root/scripts/verify-app.sh" "$mountpoint/ReTime.app"
diff -qr "$app" "$mountpoint/ReTime.app"
/usr/bin/hdiutil detach -quiet "$mountpoint"

# link(2) publishes a complete file without replacing a concurrent writer's file.
publish_dir="$(mktemp -d "$output_dir/.retime-dmg.XXXXXXXX")"
install -m 644 "$image" "$publish_dir/image.dmg"
/bin/link "$publish_dir/image.dmg" "$output"
echo "DMG: $output"
