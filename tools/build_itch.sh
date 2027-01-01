#!/bin/sh
# Builds the zip to upload to itch.io: godot/build/snekfeed-web.zip, with index.html at its top.
set -e
cd "$(dirname "$0")/.."
godot --headless --path godot --import > /dev/null 2>&1
tools/build_playtest.sh > /dev/null
python3 - <<'PY'
import pathlib
import zipfile

build = pathlib.Path("godot/build/playtest")
with zipfile.ZipFile("godot/build/snekfeed-web.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
    for file in sorted(p for p in build.rglob("*") if p.is_file()):
        out.write(file, file.relative_to(build).as_posix())
PY
ls -l godot/build/snekfeed-web.zip
