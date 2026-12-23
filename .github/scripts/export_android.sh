#!/bin/bash
# Exports and signs build/parcrun.apk, then checks it.
#
#     export_android.sh GODOT VERSION_CODE
#
# Needs JAVA_HOME, ANDROID_HOME, the Android export template, and the
# GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD variables.
set -euo pipefail
godot=$1 version_code=$2

# Godot only looks for these two in its editor settings.
settings="${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.8.tres"
if [ ! -e "$settings" ]; then
  mkdir -p "$(dirname "$settings")"
  cat > "$settings" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
SETTINGS
fi

# Android refuses to replace an app with one that has a lower version code.
cp export_presets.cfg "${TMPDIR:-/tmp}/export_presets.cfg.$$"
trap 'mv "${TMPDIR:-/tmp}/export_presets.cfg.$$" export_presets.cfg' EXIT
sed -i "s|^version/code=.*|version/code=$version_code|" export_presets.cfg

mkdir -p build
rm -f build/parcrun.apk
"$godot" --headless --export-release Android build/parcrun.apk
test -s build/parcrun.apk

tools=$(printf '%s\n' "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)
"${tools}apksigner" verify --verbose --print-certs build/parcrun.apk | grep -E '^Verifie|SHA-256 digest'
"${tools}zipalign" -c -P 16 4 build/parcrun.apk 2>/dev/null || "${tools}zipalign" -c 4 build/parcrun.apk
"${tools}aapt2" dump badging build/parcrun.apk | tee build/badging.txt |
  grep -E "^package|^application-label:|^(minS|s)dkVersion|^targetSdk|^native-code|^uses-permission" || true
grep -q "^package: name='com.endy128.parcrun' versionCode='$version_code'" build/badging.txt
rm build/badging.txt
ls -l build/parcrun.apk
