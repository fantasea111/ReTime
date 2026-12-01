#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dist="${1:-$root/dist}"
if [[ $# -gt 1 ]]; then echo "Usage: $0 [release-directory]" >&2; exit 2; fi
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$root/pack/Info.plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid release version: $version" >&2; exit 1; }
sign_identity="${RETIME_SIGN_IDENTITY:-${SHISU_SIGN_IDENTITY:--}}"
sign_keychain="${RETIME_SIGN_KEYCHAIN:-${SHISU_SIGN_KEYCHAIN:-}}"
notary_profile="${RETIME_NOTARY_PROFILE:-${SHISU_NOTARY_PROFILE:-}}"
notary_keychain="${RETIME_NOTARY_KEYCHAIN:-${SHISU_NOTARY_KEYCHAIN:-}}"
if [[ -n "$notary_profile" && "$sign_identity" == "-" ]]; then
    echo "Apple notarization requires RETIME_SIGN_IDENTITY and an installed Developer ID Application identity." >&2
    exit 2
fi
if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then "$root/scripts/check-release-tag.sh" "$GITHUB_REF_NAME"; fi
if [[ -L "$dist" ]]; then echo "Choose a release directory that is not a symlink." >&2; exit 2; fi
mkdir -p "$dist"
dist="$(cd "$dist" && pwd)"
stage="$(mktemp -d "${TMPDIR:-/tmp}/retime-release.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
base="ReTime-$version-macOS-universal"
archive="$base.zip"
image="$base.dmg"
assets=("$image" "$image.sha256" "$archive" SHA256SUMS.txt)

notarize() {
    local submission_file="$1" staple_target="$2" status submission
    local args=(submit "$submission_file" --keychain-profile "$notary_profile" --wait --output-format plist)
    if [[ -n "$notary_keychain" ]]; then args+=(--keychain "$notary_keychain"); fi
    xcrun notarytool "${args[@]}" > "$stage/notary.plist"
    status="$(/usr/bin/plutil -extract status raw "$stage/notary.plist")"
    if [[ "$status" != Accepted ]]; then
        submission="$(/usr/bin/plutil -extract id raw "$stage/notary.plist")"
        echo "Apple returned '$status' for submission $submission. Inspect its notarytool log." >&2
        return 1
    fi
    xcrun stapler staple "$staple_target"
    xcrun stapler validate "$staple_target"
}

app="$stage/build/ReTime.app"
"$root/pack/build.sh" "$stage/build"
"$root/scripts/test.sh" "$app"
if [[ -n "$notary_profile" ]]; then
    signing="$(/usr/bin/codesign --display --verbose=4 "$app" 2>&1)"
    if ! grep -q '^Authority=Developer ID Application:' <<< "$signing"; then
        echo "This signature is not from a Developer ID Application certificate." >&2
        exit 1
    fi
    /usr/bin/ditto -c -k --keepParent "$app" "$stage/notary-submission.zip"
    notarize "$stage/notary-submission.zip" "$app"
elif [[ "$sign_identity" == "-" ]]; then
    echo "Signing: ad hoc. Apple notarization has not been performed."
else
    echo "Signing: supplied identity. Apple notarization has not been performed."
fi
/usr/bin/ditto -c -k --keepParent "$app" "$stage/$archive"
/usr/bin/ditto -x -k "$stage/$archive" "$stage/unpacked"
"$root/scripts/verify-app.sh" "$stage/unpacked/ReTime.app"
if [[ -n "$notary_profile" ]]; then xcrun stapler validate "$stage/unpacked/ReTime.app"; fi
"$root/scripts/make-dmg.sh" "$app" "$stage/$image"
if [[ "$sign_identity" != "-" ]]; then
    sign_args=(--sign "$sign_identity" --timestamp --identifier com.qishi.desktopreminders.dmg)
    if [[ -n "$sign_keychain" ]]; then sign_args+=(--keychain "$sign_keychain"); fi
    /usr/bin/codesign "${sign_args[@]}" "$stage/$image"
    if [[ -n "$notary_profile" ]]; then
        notarize "$stage/$image" "$stage/$image"
        echo "Signing: Developer ID Application; both app and disk image have validated Apple notarization tickets."
    fi
    /usr/bin/codesign --verify --strict "$stage/$image"
    /usr/bin/hdiutil verify -quiet "$stage/$image"
fi
(
    cd "$stage"
    /usr/bin/shasum -a 256 "$archive" > SHA256SUMS.txt
    /usr/bin/shasum -a 256 "$image" > "$image.sha256"
    /usr/bin/shasum -a 256 -c SHA256SUMS.txt "$image.sha256"
)

# Build concurrently, serialize publication, and preserve existing signed assets.
publish="$(mktemp -d "$dist/.retime-publish.XXXXXXXX")"
lock="$dist/.retime-publish.lock"
if ! mkdir "$lock"; then rmdir "$publish"; echo "Another release is publishing in $dist." >&2; exit 1; fi
installing=0
cleanup() {
    if [[ "$installing" == 1 ]]; then
        # Roll back only our already-moved files after an interrupted installation.
        for name in "${assets[@]}"; do
            if [[ ! -e "$publish/$name" && ! -L "$dist/$name" ]] && cmp -s "$stage/$name" "$dist/$name"; then
                rm -f -- "$dist/$name"
            fi
        done
    fi
    rmdir "$lock"
    rm -rf -- "$stage" "$publish"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
count=0
for name in "${assets[@]}"; do
    if [[ -L "$dist/$name" || ( -e "$dist/$name" && ! -f "$dist/$name" ) ]]; then
        echo "Destination $dist/$name is not a regular file. Choose an empty release directory." >&2; exit 1
    fi
    if [[ -f "$dist/$name" ]]; then
        if ! cmp -s "$stage/$name" "$dist/$name"; then
            echo "Existing release files differ. They were preserved; choose a new output directory." >&2; exit 1
        fi
        count=$((count + 1))
    fi
done
if [[ "$count" == 0 ]]; then
    for name in "${assets[@]}"; do install -m 644 "$stage/$name" "$publish/$name"; done
    installing=1
    for name in "${assets[@]}"; do
        mv -n "$publish/$name" "$dist/$name"
        [[ ! -e "$publish/$name" ]] || { echo "Destination appeared while publishing: $dist/$name" >&2; exit 1; }
    done
    installing=0
elif [[ "$count" != "${#assets[@]}" ]]; then
    echo "Existing release files are incomplete. They were preserved; choose a new output directory." >&2; exit 1
else
    echo "Identical release files already exist."
fi
for name in "${assets[@]}"; do echo "Release file: $dist/$name"; done
