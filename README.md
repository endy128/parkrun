# Parcrun

A simple game written in Godot using GDScript where you control a dog driving a car through a park avoiding hedges, and swerving onto the grass for bones. It's like flappy bird but vertical.

The music and sound effects are credited in the game to their owners.

Written for my nephew and niece.

![screenshot](screenshot.png)

On Android, [download the APK](https://github.com/endy128/parkrun/releases/download/android/parcrun.apk) and open it.

## Working on it

Open the folder in Godot 4.8 and press play. Use the arrow keys, or the on-screen buttons on a phone.

The five best scores are saved on the device, in `user://high_scores.cfg`.

- `python3 tools/generate_art.py` redraws all the pixel art (needs Pillow and numpy).
- `python3 tools/generate_sounds.py` remakes the explosion and bone sounds (needs numpy).
- `godot --headless --path . --script res://tests/smoke_test.gd` plays the game on a range of screen shapes.

## Possible future additions

- Squirrels that distract the dog
- Unlockable dogs and cars

## Building for phones

- [iPhone](docs/iphone.md)
- [Android](docs/android.md)
