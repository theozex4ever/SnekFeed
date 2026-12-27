#!/bin/sh
# Builds the web version for the playtest hub, into godot/build/playtest.
set -e
cd "$(dirname "$0")/.."
rm -rf godot/build/playtest
mkdir -p godot/build/playtest
godot --headless --path godot --export-release Web build/playtest/index.html

# Godot exports a game with broken scripts without complaint, so start it once and look.
# The save folder is a throwaway one, to leave real saves alone.
trial=$(mktemp -d)
trap 'rm -rf "$trial"' EXIT
XDG_DATA_HOME="$trial" timeout 60 godot --headless --path godot --quit-after 30 > "$trial/log" 2>&1 || { cat "$trial/log"; exit 1; }
if grep -q 'SCRIPT ERROR\|Failed to load script' "$trial/log"; then
	cat "$trial/log"
	exit 1
fi
