#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dist="${1:-$root/dist}"
if [[ $# -gt 1 ]]; then echo "Usage: $0 [release-directory]" >&2; exit 2; fi
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$root/pack/Info.plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid release version: $version" >&2; exit 1; }
sign_identity="${RETIME_SIGN_IDENTITY:-${SHISU_SIGN_IDENTITY:--}}"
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
filename="ReTime-$version-macOS-universal.zip"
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
    notary_args=(submit "$stage/notary-submission.zip" --keychain-profile "$notary_profile" --wait --output-format plist)
    if [[ -n "$notary_keychain" ]]; then notary_args+=(--keychain "$notary_keychain"); fi
    xcrun notarytool "${notary_args[@]}" > "$stage/notary.plist"
    status="$(/usr/bin/plutil -extract status raw "$stage/notary.plist")"
    if [[ "$status" != Accepted ]]; then
        submission="$(/usr/bin/plutil -extract id raw "$stage/notary.plist")"
        echo "Apple returned '$status' for submission $submission. Inspect its notarytool log." >&2; exit 1
    fi
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    echo "Signing: Developer ID Application with a validated Apple notarization ticket."
elif [[ "$sign_identity" == "-" ]]; then
    echo "Signing: ad hoc. Apple notarization has not been performed."
else
    echo "Signing: supplied identity. Apple notarization has not been performed."
fi
/usr/bin/ditto -c -k --keepParent "$app" "$stage/$filename"
/usr/bin/ditto -x -k "$stage/$filename" "$stage/unpacked"
"$root/scripts/verify-app.sh" "$stage/unpacked/ReTime.app"
if [[ -n "$notary_profile" ]]; then xcrun stapler validate "$stage/unpacked/ReTime.app"; fi
(cd "$stage" && /usr/bin/shasum -a 256 "$filename" > SHA256SUMS.txt && /usr/bin/shasum -a 256 -c SHA256SUMS.txt)
# Never overwrite a hand-signed archive, unrelated checksum list, symlink or directory.
# Serialize final installation only; concurrent builds can compile independently.
publish="$(mktemp -d "$dist/.retime-publish.XXXXXXXX")"
lock="$dist/.retime-publish.lock"
if ! mkdir "$lock"; then rmdir "$publish"; echo "Another release is publishing in $dist." >&2; exit 1; fi
trap 'rmdir "$lock"; rm -rf -- "$stage" "$publish"' EXIT
for name in "$filename" SHA256SUMS.txt; do
    if [[ -L "$dist/$name" || ( -e "$dist/$name" && ! -f "$dist/$name" ) ]]; then
        echo "Destination $dist/$name is not a regular file. Choose an empty release directory." >&2; exit 1
    fi
done
if [[ -e "$dist/$filename" || -e "$dist/SHA256SUMS.txt" ]]; then
    # cmp enforces the entire one-line checksum document, including its final newline.
    if [[ ! -f "$dist/$filename" || ! -f "$dist/SHA256SUMS.txt" ]] ||
       ! cmp -s "$dist/SHA256SUMS.txt" "$stage/SHA256SUMS.txt" ||
       ! cmp -s "$dist/$filename" "$stage/$filename"; then
        echo "Existing release files differ. They were preserved; choose a new output directory." >&2; exit 1
    fi
    echo "Identical release files already exist."
else
    install -m 644 "$stage/$filename" "$publish/$filename"
    install -m 644 "$stage/SHA256SUMS.txt" "$publish/SHA256SUMS.txt"
    mv "$publish/$filename" "$dist/$filename"
    mv "$publish/SHA256SUMS.txt" "$dist/SHA256SUMS.txt"
fi
echo "Release: $dist/$filename"
echo "Checksum: $dist/SHA256SUMS.txt"
