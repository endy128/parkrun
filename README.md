# Parcrun

A simple game written in Godot using GDScript where you control a dog driving a car through a park avoiding hedges. It's like flappy bird but vertical.

The music and sound effects are credited in the game to their owners.

Written for my nephew and niece.

![screenshot](screenshot.png)

## Working on it

Open the folder in Godot 4.8 and press play. Use the arrow keys, or the on-screen buttons on a phone.

- `python3 tools/generate_art.py` redraws all the pixel art (needs Pillow and numpy).
- `godot --headless --path . --script res://tests/smoke_test.gd` plays the game on a range of screen shapes.

## Building for iPhone

GitHub Actions builds an `.ipa` on every push to `main`. Download `parcrun-ipa` from the bottom of the run's page.

Without the secrets below it is called `parcrun-unsigned.ipa`, and has to be signed before an iPhone will accept it. To have GitHub sign it, do this once:

1. Make a key and a certificate request:

   ```sh
   openssl genrsa -out ios.key 2048
   openssl req -new -key ios.key -out ios.csr -subj "/CN=Parcrun"
   ```

2. On [developer.apple.com](https://developer.apple.com/account/resources/certificates/list):
   - **Certificates**: add an *Apple Distribution* certificate, upload `ios.csr`, and download the `.cer`.
   - **Devices**: register the iPhone's UDID.
   - **Profiles**: add an *Ad Hoc* profile for `com.robotdevl1.parcrun` with that certificate and iPhone, and download it.

3. Bundle the key and certificate (it asks you to choose a password):

   ```sh
   openssl x509 -inform DER -in distribution.cer -out ios.pem
   openssl pkcs12 -export -legacy -inkey ios.key -in ios.pem -out ios.p12
   ```

4. Save them as repository secrets:

   ```sh
   base64 -w0 ios.p12 | gh secret set IOS_CERT_P12_BASE64
   base64 -w0 Parcrun.mobileprovision | gh secret set IOS_PROFILE_BASE64
   gh secret set IOS_CERT_PASSWORD
   ```

The certificate and profile last a year. This repo is public, so anyone signed in to GitHub can download the builds, and an ad hoc build lists the UDIDs of the iPhones it is for.
