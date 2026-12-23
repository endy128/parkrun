# Building for Android

GitHub Actions builds and signs `parcrun.apk` on every push to `main`, then puts it on the [Parcrun for Android](https://github.com/endy128/parkrun/releases/tag/android) release. The download link is always the same:

<https://github.com/endy128/parkrun/releases/download/android/parcrun.apk>

## Installing it

Open the link on an Android phone (Android 7 or later), open the downloaded file, and allow the browser to install apps when asked. Android warns about any app from outside the Play Store. Newer versions install over the top and keep the high scores.

## The signing key

Android only updates an app if the new version is signed with the same key, so **back up the keystore and its password**. Without them, everyone has to uninstall the game before they can install a newer build.

A new key is only needed if the project gets a new owner or the old one is lost:

```sh
keytool -genkeypair -keystore parcrun-release.keystore -storetype PKCS12 -alias parcrun \
  -keyalg RSA -keysize 4096 -validity 20000 -dname "CN=Parcrun"
base64 -w0 parcrun-release.keystore | gh secret set ANDROID_KEYSTORE_BASE64
gh secret set ANDROID_KEYSTORE_PASSWORD
```

## Building it yourself

In Godot 4.8 use **Project > Export > Android** with the same keystore, or run `.github/scripts/export_android.sh`, which says at the top what it needs.
