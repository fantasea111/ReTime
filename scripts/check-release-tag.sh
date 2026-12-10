#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$root/pack/Info.plist")"
build="$(/usr/bin/plutil -extract CFBundleVersion raw "$root/pack/Info.plist")"
project="$root/windows/ReTime.csproj"
windows_version="$(/usr/bin/xmllint --xpath 'string(/Project/PropertyGroup/Version)' "$project")"
windows_build="$(/usr/bin/xmllint --xpath 'string(/Project/PropertyGroup/FileVersion)' "$project")"
manifest_version="$(/usr/bin/xmllint --xpath 'string(/*[local-name()="assembly"]/*[local-name()="assemblyIdentity"]/@version)' "$root/windows/app.manifest")"
if [[ $# -ne 1 || "${1:-}" != "v$version" ]]; then
    echo "Expected the release tag v$version from pack/Info.plist." >&2
    exit 1
fi
if [[ "$windows_version" != "$version" || "$windows_build" != "$version.$build" || "$manifest_version" != "$version.0" ]]; then
    echo "macOS and Windows release versions differ. Check pack/Info.plist, windows/ReTime.csproj and windows/app.manifest." >&2
    exit 1
fi
echo "Validated release tag v$version and build $build on both platforms"
