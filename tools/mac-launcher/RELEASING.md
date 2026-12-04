# Publishing macOS builds

Build the front end and campaign with [the macOS build instructions](../../docs/MACOS_METAL.md).
The Metal renderer base is [GRFS Recomp 4.1.1](https://github.com/alex-stampede/GRFS-Recomp/releases/tag/v4.1.1).
The dependencies used for the first release come from XeniOS revision
[`9b38208320963314340fc547f8b766185f9adad5`](https://github.com/xenios-jp/XeniOS/tree/9b38208320963314340fc547f8b766185f9adad5).

Use a new semantic version and a strictly higher numeric build. The first public release is
0.1.9, build 10. Package the app in a staging directory using the approved launcher artwork.
Supply all three branding resources to avoid a blank hero or the generic macOS icon.

```bash
version=0.1.10
build=11
tag="v$version"
zip=GRAW-Recomp-macOS-arm64.zip
stage="$(mktemp -d)"
art=/path/to/launcher-artwork
tools/mac-launcher/package.sh "$stage/GRAW Recomp.app" "$art/LauncherBackground.webp" "$art/GRAW.icns" "$version" "$build" "$art/LauncherTitle.png"
ditto -c -k --keepParent "$stage/GRAW Recomp.app" "$stage/$zip"
unzip -tq "$stage/$zip"
codesign --verify --deep --strict "$stage/GRAW Recomp.app"

swiftc tools/mac-launcher/Updates.swift tools/mac-launcher/sign-update.swift -o "$stage/sign-update"
key="$HOME/Library/Application Support/GRAW Recomp/Release Signing/ed25519.key"
"$stage/sign-update" sign "$key" "$version" "$build" "$stage/$zip" \
  "https://github.com/alex-stampede/GRAW-Recomp/releases/download/$tag/$zip" 15.0 \
  "Describe the changes here." "$stage/update.json"
(cd "$stage" && shasum -a 256 "$zip" > SHA256SUMS.txt)
```

The local maintainer key corresponds to the public key embedded in the launcher. Keep a secure
backup of the private key outside the repository. Use that same key for future releases.

Run `python3 -I tools/audit_repo.py` against the staged source before pushing. Review the ZIP's
contents and launch the packaged app with your own disc. Create a draft GitHub release with
the ZIP, `update.json`, and `SHA256SUMS.txt`. After checking the assets, publish it as the
latest stable release. The launcher verifies the manifest signature, ZIP size and hash, app
identifier, build number and code signature before replacing its app. Game data, saves and
caches remain under Application Support.

Builds through 0.1.8 must be upgraded once by downloading the app from GitHub. The GitHub
update channel starts with 0.1.9.
