#!/bin/bash
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.
#
# Builds a Windows release of ffxiv-raidsimmer, laid out as FRU-Sim's releases are: a flat zip of
# ffxiv-raidsimmer.exe and its .pck, exported from this source, plus the art pack beside them as
# ffxiv-raidsimmer-art.pck (which ArtPack loads from beside the exe). The art isn't in this
# repository; the art pack is built from a FRU-Sim release (see ANOMECH.md) and kept private.
#   tools/release_build.sh VERSION
# Environment:
#   GODOT     the Godot 4.7 console executable, with Godot 4.7's export templates installed
#   ART_PACK  the art pack, from tools/art_pack_build.tscn (e.g. fru-sim-art.pck)
# Writes build/ffxiv-raidsimmer-VERSION/ and build/ffxiv-raidsimmer-VERSION.zip (+ .sha256).
set -e
VERSION=$1
if [ -z "$VERSION" ]; then echo "usage: tools/release_build.sh VERSION" >&2; exit 2; fi
REPO=$(cd "$(dirname "$0")/.." && pwd)
GODOT=${GODOT:-godot}
if [ ! -f "$ART_PACK" ]; then echo "set ART_PACK to the art pack (tools/art_pack_build.tscn makes it)" >&2; exit 2; fi
winpath() { command -v cygpath > /dev/null && cygpath -w "$1" || echo "$1"; }

cd "$REPO"
if [ -n "$(git status --porcelain)" ]; then echo "warning: the working tree has uncommitted changes" >&2; fi
NAME=ffxiv-raidsimmer-$VERSION
OUT=build/$NAME
rm -rf "$OUT" "build/$NAME.zip"
mkdir -p "$OUT"
# Scenes are exported as text (project.godot: editor/export/convert_text_resources_to_binary):
# converting them loads them, and without the art on disk every texture they name is lost.
echo "exporting $(git describe --always --dirty) as $NAME..."
timeout 900 "$GODOT" --headless --path . --export-release "ffxiv-raidsimmer Windows" "$OUT/ffxiv-raidsimmer.exe" \
  > "build/$NAME-export.log" 2>&1
# Only the art 1.8.0 lacks (the boot splash) may fail to load.
ERRORS=$(grep ERROR "build/$NAME-export.log" | grep -v 'alpha.png' | grep -v 'src_image.is_null' || true)
if [ ! -f "$OUT/ffxiv-raidsimmer.exe" ] || [ ! -f "$OUT/ffxiv-raidsimmer.pck" ] || [ -n "$ERRORS" ]; then
  echo "export failed; see build/$NAME-export.log" >&2; echo "$ERRORS" | head -20 >&2; exit 1
fi
cp "$ART_PACK" "$OUT/ffxiv-raidsimmer-art.pck"
powershell -NoProfile -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; \
  [IO.Compression.ZipFile]::CreateFromDirectory('$(winpath "$REPO/$OUT")', '$(winpath "$REPO/build/$NAME.zip")', 'Optimal', \$false)"
(cd build && sha256sum "$NAME.zip" > "$NAME.zip.sha256")
ls -la "$OUT" "build/$NAME.zip"
cat "build/$NAME.zip.sha256"
