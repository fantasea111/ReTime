#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ $# -gt 1 ]]; then echo "Usage: $0 [existing-app-bundle]" >&2; exit 2; fi
if [[ $# -eq 0 ]]; then
    "$root/pack/build.sh"
    app="$root/build/ReTime.app"
else
    app="$1"
fi
"$root/scripts/verify-app.sh" "$app"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/retime-tests.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT
cache_dir="${RETIME_MODULE_CACHE:-${SHISU_MODULE_CACHE:-$root/.build/module-cache}}"
mkdir -p "$cache_dir"
flags=(-swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos13.0"
       -sdk "$(xcrun --sdk macosx --show-sdk-path)" -module-cache-path "$cache_dir")
model_sources=("$root/src/Localization.swift" "$root/src/ReminderStore.swift")
xcrun swiftc "${flags[@]}" "${model_sources[@]}" "$root/tests/CoreChecks.swift" -o "$scratch/core"
"$scratch/core"
xcrun swiftc "${flags[@]}" "${model_sources[@]}" "$root/src/EnglishTime.swift" "$root/src/Agenda.swift" "$root/tests/AgendaChecks.swift" -o "$scratch/agenda"
"$scratch/agenda"
xcrun swiftc "${flags[@]}" -D DESKTOP_CHECKS "$root"/src/*.swift "$root/tests/DesktopChecks.swift" -o "$scratch/desktop"
"$scratch/desktop"
