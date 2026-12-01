#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$root/pack/Info.plist")"
if [[ $# -ne 1 || "${1:-}" != "v$version" ]]; then
    echo "Expected the release tag v$version from pack/Info.plist." >&2
    exit 1
fi
echo "Validated release tag v$version"
