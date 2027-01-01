#!/bin/sh
# Builds both Android files, signed with the Play upload key, into godot/build/android:
#   SnekFeed.aab  to upload to Google Play
#   SnekFeed.apk  the same game, to install straight onto a phone
# ANDROID_HOME, JAVA_HOME (Java 17) and SNEKFEED_KEYS (the folder with the key) can point elsewhere.
set -e
cd "$(dirname "$0")/.."
: "${ANDROID_HOME:=$HOME/Android/Sdk}"
: "${SNEKFEED_KEYS:=$HOME/Android/keys}"
[ -d "$HOME/Android/jdk-17" ] && : "${JAVA_HOME:=$HOME/Android/jdk-17}"
export ANDROID_HOME JAVA_HOME

# Settings of our own, so the editor's stay as they are.
XDG_CONFIG_HOME=$(mktemp -d)
export XDG_CONFIG_HOME
trap 'rm -rf "$XDG_CONFIG_HOME"' EXIT
mkdir "$XDG_CONFIG_HOME/godot"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.8.tres" <<END
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
END

export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$SNEKFEED_KEYS/snekfeed-upload.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=snekfeed
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat "$SNEKFEED_KEYS/snekfeed-upload.password")
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
# Godot insists on a debug key even for release exports; nothing is signed with this one.
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$SNEKFEED_KEYS/unused-debug.keystore"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android

out=godot/build/android
mkdir -p "$out"
rm -f "$out/SnekFeed.aab" "$out/SnekFeed.apk" "$out/SnekFeed.apk.idsig"
godot --headless --path godot --import > /dev/null 2>&1
godot --headless --path godot --export-release Android build/android/SnekFeed.apk
godot --headless --path godot --install-android-build-template \
	--export-release "Android Play" build/android/SnekFeed.aab

"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify "$out/SnekFeed.apk"
"$JAVA_HOME/bin/jarsigner" -verify "$out/SnekFeed.aab" | grep -q 'jar verified'
ls -l "$out"
