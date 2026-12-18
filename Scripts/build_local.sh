#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-"$PWD/build"}
mkdir -p "$out"
stage=$(mktemp -d)
app="$stage/GeminiIntel.app"
helper="$stage/GeminiIntelLauncher.app"
build_target() {
    local name=$1 source=$2 id=$3 dest=$4
    mkdir -p "$dest/Contents/MacOS"
    sed -e "s/\$(EXECUTABLE_NAME)/$name/g" -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$id/g" "Config/$name-Info.plist" > "$dest/Contents/Info.plist"
    plutil -lint "$dest/Contents/Info.plist"
    local files=()
    while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$source" Sources/Shared -name '*.swift' -print0)
    swiftc -enable-upcoming-feature IsolatedDefaultValues -module-cache-path "$out/cache" -whole-module-optimization -parse-as-library "${files[@]}" -o "$dest/Contents/MacOS/$name"
}
build_target GeminiIntelLauncher Sources/GeminiIntelLauncher com.example.GeminiIntel.launcher "$helper"
codesign --force -s - "$helper"
codesign --verify --strict "$helper"
ditto -c -k --keepParent --norsrc "$helper" "$out/GeminiIntelLauncher.zip"
echo "Launcher: $out/GeminiIntelLauncher.zip"
if [[ "${LAUNCHER_ONLY:-0}" == 1 ]]; then exit 0; fi
build_target GeminiIntel Sources/GeminiIntelApp com.example.GeminiIntel "$app"
mkdir -p "$app/Contents/Resources"
cp Config/LocalCheck.html "$app/Contents/Resources/"
codesign --force -s - "$app"
codesign --verify --deep --strict "$app"
ditto -c -k --keepParent --norsrc "$app" "$out/GeminiIntel.zip"
echo "Signed app: $app"
echo "Archive: $out/GeminiIntel.zip"
