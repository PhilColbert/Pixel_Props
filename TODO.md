# Pixel Props: to-do list

Last updated: 28 November 2026. Tick a box by changing `[ ]` to `[x]`.

## 1. Get a prop to test with
- [ ] Get a real prop with LEDs.

## 2. Can try now with just the ESP32 board and the app
These don't need LEDs. Tick any you've already checked.
- [ ] Build and flash the latest code (`idf.py build flash monitor` in `esp32`).
- [ ] Set the prop type to Pixel dragon, let it restart, and check the app's first screen shows "Pixel dragon" with the three-blade icon.
- [ ] Upload the latest `esp32\build\pixel_props.bin` to the update server.
- [ ] Run a Wi-Fi update from the app. Look in the log for `Update: image buffer released` and `Update: server replied`. (You reported "yeah works" on 27 Nov. Repeat with the latest code.)
- [ ] Check the app shows the update percentage, speed and time left.
- [ ] Check the app shows "Update finished", and the prop restarts without the 30 second wait (the app replies `^ok`).
- [ ] Check what the app shows if an update fails (for example, a wrong Wi-Fi password). Some failures may show "No reply from the prop" instead of "Update failed".
- [ ] After an update, check the prop is running the new software and Bluetooth reconnects.
- [ ] Check the update form accepts a Wi-Fi name with spaces or symbols, if you have a network to try (31 characters maximum).

## 3. Needs the real prop
- [ ] Check patterns and sequences display correctly.
- [ ] Send a new image from the app, then check it displays.
- [ ] Run a Wi-Fi update with no USB cable connected. Keep a way to flash by USB in case it fails.
- [ ] If it has 512 LEDs: check the startup log says `number_leds=512`.
- [ ] If it has 512 LEDs: try a 512-wide 8-bit BMP. Check the picture, speed and Wi-Fi updating.
- [ ] If it is a three-spoke prop (dragon or fans): check what all three spokes show. A limited code search found nothing writing image data to spokes 2 and 3.
- [ ] Check the flash size of any older props (4MB or 16MB).

## 4. Housekeeping
- [ ] Commit and push the latest app changes (`flutter/lib/pages.dart` differed from GitHub on 28 Nov). Run `git status` first.
- [ ] Work only in `pixelprops-repo`. Treat the older project folders as backups, and delete them only when you're sure.
- [ ] Keep any flash backups private, as they may contain passwords.
- [ ] Check the public repo for anything private. `flutter_native_integration.env` is on GitHub; it is a generated file that held local folder paths when last checked.
- [ ] Check whether the old public repo `PhilColbert/pixelprops` should stay public (its contents haven't been checked).

## 5. To decide (don't change without a clear yes)
- [ ] Reduce the colour table: `CRGB palette[3000]` to `[256]` in `Bitmap.h`. Saves 8,232 bytes of RAM.
- [ ] After an update the app shows "Done" and says to restart the app. Decide whether you still want a "Restart app" pop-up.
- [ ] Speed up Wi-Fi updates (Bluetooth stays on).
- [ ] Secure the updates. They use plain HTTP, and no check that the file is genuine was found.
- [ ] More image space: try an 8MB or 16MB board.
- [ ] More image space: line compression for BMPs.
- [ ] Smaller update-only program: build a test one and measure it.

## 6. Known code issues (not fixed)
- [ ] Line counter `tick` stops at 255: lines after 256 aren't reached in continuous playback, and some shorter images can jump when it wraps.
- [ ] Number of LEDs: the text from the app has no end marker before it is converted to a number.
- [ ] Wi-Fi name and password buffers on the prop are 32 characters. The update form limits entry to 31, but the prop itself doesn't check.
- [ ] If an update stops early, the prop can keep retrying.
- [ ] A changed Wi-Fi name is only loaded when the prop starts.
