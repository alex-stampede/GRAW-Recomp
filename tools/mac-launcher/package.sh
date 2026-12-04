#!/bin/bash
set -euo pipefail

if [[ $# != 5 && $# != 6 ]]; then
    echo "Usage: $0 <output.app> <background.webp> <icon.icns> <version> <build> [title.png]" >&2
    exit 2
fi
output="$1"; art="$2"; icon="$3"; version="$4"; build="$5"; title="${6:-}"
[[ "$output" == *.app && ! -e "$output" && ( "$art" == "-" || -r "$art" ) && ( "$icon" == "-" || -r "$icon" ) ]]
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build" =~ ^[1-9][0-9]*$ ]]
launcher="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$launcher/../.." && pwd)"
parent="$(cd "$(dirname "$output")" && pwd)"
output="$parent/$(basename "$output")"
stage="$(mktemp -d "$parent/.graw-package.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
app="$stage/$(basename "$output")"
resources="$app/Contents/Resources"
mkdir -p "$resources" "$app/Contents/MacOS"

stage_game() {
    local build_dir="$1" binary="$2" game="$3" identifier="$4" name
    local dest="$game/Contents/MacOS"
    mkdir -p "$dest" "$game/Contents/Resources"
    if [[ "$icon" != "-" ]]; then cp "$icon" "$game/Contents/Resources/GRAW.icns"; fi
    cat > "$game/Contents/Info.plist" <<GAMEPLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>GRAW</string>
    <key>CFBundleDisplayName</key><string>Ghost Recon Advanced Warfighter</string>
    <key>CFBundleExecutable</key><string>$binary</string>
    <key>CFBundleIdentifier</key><string>$identifier</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>$build</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    $(if [[ "$icon" != "-" ]]; then echo "<key>CFBundleIconFile</key><string>GRAW.icns</string>"; fi)
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
    <key>GCSupportsGameMode</key><true/>
    <key>LSSupportsGameMode</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
GAMEPLIST
    for name in "$binary" librexruntime.dylib librexgpu-metal.dylib; do
        local path="$build_dir/$name"
        /usr/bin/lipo -verify_arch arm64 "$path"
        if ! /usr/bin/vtool -show-build "$path" | awk '$1 == "minos" && $2 == "15.0" { found=1 } END { exit !found }'; then
            echo "Build $path with CMAKE_OSX_DEPLOYMENT_TARGET=15.0 first." >&2
            exit 1
        fi
        cp "$path" "$dest/$name"
        /usr/bin/codesign --force --sign - "$dest/$name"
    done
    /usr/bin/codesign --force --sign - "$game"
    /usr/bin/codesign --verify --deep --strict "$game"
}
stage_game "$repo/port/out/build/mac-arm64-release" graw "$resources/GRAW Game.app" local.graw360.metal.game
stage_game "$repo/port-yeti/out/build/mac-arm64-release" grawyeti "$resources/GRAW Campaign.app" local.graw360.metal.campaign
swiftc -target arm64-apple-macos15.0 -module-cache-path "$stage/module-cache" -O \
    "$launcher/main.swift" "$launcher/DiscMedia.swift" "$launcher/Updates.swift" -o "$app/Contents/MacOS/GRAWLauncher"
install -m755 "$launcher/launch-graw" "$resources/launch-graw"
install -m644 "$launcher/apply-update.sh" "$resources/apply-update.sh"
if [[ "$art" != "-" ]]; then cp "$art" "$resources/LauncherBackground.webp"; fi
if [[ "$icon" != "-" ]]; then cp "$icon" "$resources/GRAW.icns"; fi
install -m644 "$launcher/update-public-key.txt" "$resources/update-public-key.txt"
mkdir -p "$resources/Licenses"
cp "$repo/LICENSE" "$repo/NOTICE" "$repo/LICENSES/ReXGlue-BSD-3-Clause.txt"    "$repo/LICENSES/Xenia-BSD-3-Clause.txt" "$resources/Licenses/"
if [[ -n "$title" ]]; then cp "$title" "$resources/LauncherTitle.png"; fi
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>GRAW Recomp</string>
    <key>CFBundleDisplayName</key><string>GRAW Recomp</string>
    <key>CFBundleExecutable</key><string>GRAWLauncher</string>
    <key>CFBundleIdentifier</key><string>local.graw360.metal.rc1</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>$build</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    $(if [[ "$icon" != "-" ]]; then echo "<key>CFBundleIconFile</key><string>GRAW.icns</string>"; fi)
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --deep --strict "$app"
mv "$app" "$output"
echo "$output"
