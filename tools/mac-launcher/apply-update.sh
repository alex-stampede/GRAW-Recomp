#!/bin/bash
set -euo pipefail
source_app="$1"
target="$2"
pid="$3"
parent="$(dirname "$target")"
state="$HOME/Library/Application Support/GRAW Recomp/Metal RC1"
mkdir -p "$state/logs"
exec >>"$state/logs/update.log" 2>&1
stage="$(mktemp -d "$parent/.graw-update.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
/usr/bin/ditto "$source_app" "$stage/next.app"
/usr/bin/codesign --verify --deep --strict "$stage/next.app"
for ((i=0; i<80; i++)); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.25
done
if kill -0 "$pid" 2>/dev/null; then
    echo "El launcher sigue abierto. Instala la actualización otra vez."
    exit 1
fi
backups="$parent/.graw-backups"
mkdir -p "$backups"
backup="$(mktemp -d "$backups/build.XXXXXXXX")/GRAW Metal RC1.app"
mv "$target" "$backup"
if ! mv "$stage/next.app" "$target"; then
    mv "$backup" "$target"
    /usr/bin/open "$target"
    exit 1
fi
/usr/bin/open "$target"
