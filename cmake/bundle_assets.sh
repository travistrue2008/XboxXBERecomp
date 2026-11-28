#!/bin/sh
# Copy a game's files into an Apple app bundle (XBE_BUNDLE_ASSETS, run by the build before signing).
#
#   bundle_assets.sh <game folder> <destination> [top-level entry to leave out ...]
#
# APFS clones (cp -c): the copy is near instant and takes no extra space until either side changes.
# Host artefacts that can sit in a development assets folder - logs, the shader cache, the hard disk,
# crash dumps, settings, dot-files (Finder metadata, build stamps) - are never game data and are always left out.
set -eu

src="$1"
dst="$2"
shift 2

[ -d "$src" ] || { echo "bundle_assets: no game folder at $src" >&2; exit 1; }
src="$(cd "$src" && pwd -P)"   # through a symlinked assets folder to the real files

rm -rf "$dst"
mkdir -p "$dst"

skip() {
    name="$1"
    shift
    lower="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"
    case "$lower" in
        .*|logs|log|shadercache|shader_cache|hdd|crashdumps|settings|settings.toml|*.log|*.dmp|*.iso) return 0 ;;
    esac
    for x in "$@"; do
        [ "$lower" = "$(printf '%s' "$x" | tr '[:upper:]' '[:lower:]')" ] && return 0
    done
    return 1
}

count=0
for entry in "$src"/* "$src"/.[!.]*; do
    [ -e "$entry" ] || continue
    name="$(basename "$entry")"
    if skip "$name" "$@"; then
        echo "bundle_assets: leaving out $name"
        continue
    fi
    cp -cR "$entry" "$dst/" 2>/dev/null || cp -R "$entry" "$dst/"   # clone on APFS, plain copy elsewhere
    count=$((count + 1))
done
echo "bundle_assets: $count entries from $src"
