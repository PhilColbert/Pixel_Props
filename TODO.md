# Pixel Props: to-do list

Last updated: 30 November 2026. Tick a box by changing `[ ]` to `[x]`.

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

## 7. Dragon staff: animated GIFs
The app turns the GIF into frames and the prop plays one frame at a time, so the animation runs while the IMU keeps the picture still.
- [ ] **Try first (quick):** the app turns the GIF into one tall 8-bit BMP, with 71x71 frames stacked top to bottom. The prop sees a dragon image that is a whole number of 71-pixel frames tall and draws one frame at a time on a timer. Uses the existing upload, storage and BMP reader. Limited by the 30K upload buffer: about 5 frames at 8-bit, or 11 at 4-bit.
- [ ] **Then (longer animations):** use a proper animation file: a small header (size, frame count, one shared palette, the delay for each frame), then the frames. The prop writes it to flash as it arrives instead of collecting it in RAM, so it is only limited by storage: about 300 8-bit frames on a 4MB prop. Play by reading one frame (about 5K, about 1.3 ms) into a second buffer while the current frame is drawn.
- [ ] In the app, convert GIF to frames with the Dart `image` package: read the frames and delays, resize to 71x71, crop to the circle, and make one palette for all frames so colours don't flicker.
- [ ] Only change frame at the top of a turn, so you never see half of one frame and half of the next.
- [ ] Keep both ends of the staff on the same frame: share the start time over Bluetooth and work out the frame from the clock.
- [ ] On the ESP32-PICO-V3-02 (2MB PSRAM), a whole animation could be kept in memory.

## 8. Free up RAM (measure first, don't change without a clear yes)
More flash storage doesn't give more RAM. Only about 34K is spare in normal use (64K free during an update, after the 30K pattern buffer is released).
- [ ] **Measure first:** at start-up, print the free heap, the largest single free block, and each task's unused stack, so the real numbers are known.
- [ ] Bluetooth task stacks: `CONFIG_BT_BTC_TASK_STACK_SIZE` and `CONFIG_BT_BTU_TASK_STACK_SIZE` are 16384 each. Try 6-8K each. Saves about 16-20K. Check the stacks don't overflow.
- [ ] Fewer Bluetooth connections: `CONFIG_BTDM_CTRL_BLE_MAX_CONN=9` and `CONFIG_BT_ACL_CONNECTIONS=7`. Try 3-4 (phone, the other end of the staff, multi-prop). Saves about 5-10K. Check multi-prop still connects.
- [ ] Colour table `CRGB palette[3000]` to `[256]` in `Bitmap.h`. Saves 8.2K. (Same as the item in section 5.)
- [ ] `sequence_to_save[7000]` is always in RAM. Borrow it only while a sequence is being received. Saves 7K. Careful: it also holds the default sequence.
- [ ] `CONFIG_BTDM_SCAN_DUPL_CACHE_SIZE=200`: reduce. Saves about 1-2K.
- [ ] Bigger job: switch from Bluedroid to NimBLE Bluetooth. Saves about 50K or more, but all the prop's Bluetooth code changes.
- [ ] Don't enlarge `pattern_to_save` (30K) on the current ESP32. It would leave almost no RAM free. For big files, write uploads straight to flash instead (section 7).


my stuff

- add pattern selector in sequence aswell.
- Store as jpg?
- Look into animating vids
- Sd card for memory
- video into gif
- updater only use 5 pixels to keep power down and for smaller props
- sharpening doesnt work at all
- check correct icons when seatching , poi doesnt seem to be correct
- run another thread that if it deosnt get to a certain point by a certain time, it reflashes the updaterprop
- start up for dragon remove flashing bit
- dragon image upload needs to stay at specified pixel rate in preview
- work out why some images arent being displayed or no pattern appears
- Two pieces of pla printed lengthwise and then push together, space inside for lead, so can just undo tubes pull out and then change lead position? Make spacers perhaps ? To adjust where to go? 
  
  
