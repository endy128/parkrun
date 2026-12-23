#!/usr/bin/env bash
# Signs an iOS app on a GitHub Mac runner.
#
#   sign_app.sh path/to/Game.app adhoc|appstore
#
# Reads CERT (base64 .p12), CERT_PASSWORD and PROFILE (base64 .mobileprovision).
set -euo pipefail

app=$1
kind=$2
work=$(mktemp -d)
keychain="$work/signing.keychain-db"
keychain_password=$(uuidgen)
trap 'security delete-keychain "$keychain" 2>/dev/null || true; rm -rf "$work"' EXIT

fail() { echo "::error::$1"; exit 1; }
plist() { /usr/libexec/PlistBuddy -c "$2" "$1" 2>/dev/null; }

echo "$CERT" | base64 --decode > "$work/cert.p12"
echo "$PROFILE" | base64 --decode > "$app/embedded.mobileprovision"
security cms -D -i "$app/embedded.mobileprovision" > "$work/profile.plist" || fail "The provisioning profile cannot be read"

# Catch the wrong kind of profile here rather than after a long upload.
if plist "$work/profile.plist" 'Print :ProvisionedDevices' > /dev/null; then
  [ "$kind" = adhoc ] || fail "This is an ad hoc profile. TestFlight needs an App Store Connect one"
else
  [ "$kind" = appstore ] || fail "This profile has no devices in it. Installing directly needs an ad hoc one"
fi

# The app may only claim what the profile allows. The project has a placeholder
# bundle ID, so take the real one from the profile and keep it out of the log.
entitlements="$work/entitlements.plist"
/usr/libexec/PlistBuddy -x -c 'Print :Entitlements' "$work/profile.plist" > "$entitlements"
bundle_id=$(plist "$app/Info.plist" 'Print :CFBundleIdentifier')
allowed=$(plist "$entitlements" 'Print :application-identifier')
team=${allowed%%.*}
case "${allowed#*.}" in
  '*')
    [ "$kind" = adhoc ] || fail "TestFlight needs a profile made for the app's own bundle ID, not a wildcard one"
    plist "$entitlements" "Set :application-identifier $team.$bundle_id"
    ;;
  *.parcrun)
    bundle_id=${allowed#*.}
    echo "::add-mask::$bundle_id"
    plist "$app/Info.plist" "Set :CFBundleIdentifier $bundle_id"
    ;;
  *) fail "The provisioning profile is for a different app: its bundle ID does not end in .parcrun" ;;
esac

security create-keychain -p "$keychain_password" "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/cert.p12" -P "$CERT_PASSWORD" -f pkcs12 -T /usr/bin/codesign -k "$keychain" ||
  fail "The .p12 cannot be opened. Check its password, and that it was exported with -legacy"
security set-key-partition-list -S apple-tool:,apple: -k "$keychain_password" "$keychain" > /dev/null
security list-keychains -d user -s "$keychain" login.keychain-db
identity=$(security find-identity -v -p codesigning "$keychain" | awk '/^ *1\)/ {print $2}')
[ -n "$identity" ] || fail "The .p12 has no valid signing certificate in it. It may have expired"
python3 "$(dirname "$0")/cert_in_profile.py" "$work/profile.plist" "$identity" ||
  fail "The .p12 holds a different certificate from the one the profile was made with"

if [ -d "$app/Frameworks" ]; then
  find "$app/Frameworks" -mindepth 1 -maxdepth 1 -exec codesign --force --sign "$identity" --keychain "$keychain" {} \;
fi
codesign --force --sign "$identity" --keychain "$keychain" --entitlements "$entitlements" "$app"
codesign --verify --deep --strict --verbose=2 "$app"
