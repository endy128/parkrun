# Parcrun

A simple game written in Godot using GDScript where you control a dog driving a car through a park avoiding hedges, and swerving onto the grass for bones. It's like flappy bird but vertical.

The music and sound effects are credited in the game to their owners.

Written for my nephew and niece.

![screenshot](screenshot.png)

## Working on it

Open the folder in Godot 4.8 and press play. Use the arrow keys, or the on-screen buttons on a phone.

The five best scores are saved on the device, in `user://high_scores.cfg`.

- `python3 tools/generate_art.py` redraws all the pixel art (needs Pillow and numpy).
- `python3 tools/generate_sounds.py` remakes the explosion and bone sounds (needs numpy).
- `godot --headless --path . --script res://tests/smoke_test.gd` plays the game on a range of screen shapes.

## Possible future additions

- Squirrels that distract the dog
- Unlockable dogs and cars

## Building for iPhone

GitHub Actions builds an `.ipa` on every push to `main`. Download `parcrun-ipa` from the bottom of the run's page.

It is called `parcrun-unsigned.ipa`, which a signing service such as appdb can sign and install.

### Uploading to TestFlight

On the repo's **Actions** tab choose **iOS build**, **Run workflow**, tick **Upload this build to TestFlight**, and run it. The build shows up in App Store Connect after Apple has processed it.

This needs some one-time setup. The secrets belong to the repo's owner, so first run `gh auth switch -u endy128`.

1. Bundle an *Apple Distribution* certificate and its private key. Choose a password when asked; `-legacy` matters, because Macs cannot open the newer format.

   ```sh
   openssl pkcs12 -export -legacy -inkey appdb_private.key -in appdb_cert.pem -out parcrun.p12
   base64 -w0 parcrun.p12 | gh secret set IOS_CERT_P12_BASE64
   gh secret set IOS_CERT_PASSWORD
   ```

2. On [developer.apple.com](https://developer.apple.com/account/resources/profiles/list) add an **App Store Connect** distribution profile for your own bundle ID, such as `com.example.parcrun`, using that certificate. It has to end in `.parcrun`. Wildcard and ad hoc profiles do not work here.

   ```sh
   base64 -w0 Parcrun_App_Store.mobileprovision | gh secret set IOS_APPSTORE_PROFILE_BASE64
   ```

3. In [App Store Connect](https://appstoreconnect.apple.com/access/integrations/api), under **Users and Access > Integrations**, add a team key with the *App Manager* role. The key can only be downloaded once.

   ```sh
   gh secret set APPSTORE_KEY_P8 < AuthKey_XXXXXXXXXX.p8
   gh secret set APPSTORE_KEY_ID      # the XXXXXXXXXX part
   gh secret set APPSTORE_ISSUER_ID   # shown above the list of keys
   ```

4. The app has to exist in App Store Connect with that same bundle ID. The project only has a placeholder; the real ID is read from the profile when the app is signed.

The certificate and profile last a year. For a new release, raise `config/version` in `project.godot`; build numbers take care of themselves.

### Signing for your own iPhone on GitHub

Optional. With an ad hoc profile (a wildcard one is fine) saved as `IOS_PROFILE_BASE64`, next to the certificate secrets above, every build is signed and called `parcrun.ipa`. This repo is public, so anyone signed in to GitHub can download the builds, and an ad hoc build lists the UDIDs of the iPhones it is for.
