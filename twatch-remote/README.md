# T-Watch remote for Pixel Props

A test wrist remote for the LilyGO T-Watch 2020 V1. It is a separate program from the prop firmware, and needs only ESP-IDF 6.1.1 (no Arduino or other libraries).

## Build and put it on the watch

From this folder, in an ESP-IDF terminal:

    idf.py build
    idf.py -p COM13 flash monitor

Use the watch's own port if it isn't COM13. This replaces the program that is on the watch now. Ctrl+] leaves the monitor.

For a V3 watch, run `idf.py menuconfig`, open **T-Watch remote** and choose V3. There is no setting for a V2.

## Use it

1. Switch the prop on. The watch looks for props for 5 seconds. Tap **Look again** if yours isn't there.
2. Tap a prop's name.
3. The moving picture is the pattern the prop is playing, with its name under it. Below that: back, play, next, then pause and stop. Bottom: brightness 1 to 7 (1 to 5 on prop firmware before 2.7.040).
4. The watch buzzes when the prop has taken the command. A button shows a white "!" on red if it didn't.
5. The screen goes dark after a minute, but the prop stays connected. The first tap only wakes the screen. A short press of the side button also turns the screen on and off.
6. The arrow at the top left goes back to the list. Holding the side button for about 4 seconds switches the watch off.

## Good to know

- Connect to a leading prop or Pixel Conductor, and its linked props should follow next, back, pause and stop. Brightness only changes the prop you are connected to.
- Each pattern in a sequence has its own brightness, so the prop may change it again at the next pattern.
- Play works on the sequence. It may do nothing if the phone last started a single pattern.
- It can't connect to a prop with a connection password yet.
- After connecting, the pattern shows when the prop moves on to its next one. A "play forever" pattern shows after a few seconds, on prop firmware from 2.7.042.
- The watch has pictures of the phone app's sample patterns only. Any other pattern shows its name.
- The prop doesn't send a name for a single pattern started from the phone, for next or back while it is paused, or while it is following another prop, so what the watch shows can be out of date then.
- The watch is updated by USB only.
- To change how long the screen stays on, edit `SCREEN_OFF_MS` in `main/main.cpp`. Longer uses more battery.

## Files

| File | What it does |
|---|---|
| `main/main.cpp` | What happens when you tap, and the screen going dark |
| `main/screens.h` | What the screens look like, their colours and button positions |
| `main/prop_link.cpp`, `.h` | Bluetooth: finding a prop, connecting, sending commands |
| `main/watch_hw.cpp`, `.h` | The watch's power chip, screen, touch, motor and side button |
| `main/patterns.h`, `main/patterns/` | The pattern pictures kept on the watch, and how to add one |
| `main/canvas.h` | Drawing shapes and text |
| `main/fonts/` | FreeSans fonts from the Adafruit GFX library, with its licence |
| `main/Kconfig.projbuild` | The V1 or V3 setting |
| `sdkconfig.defaults` | ESP-IDF settings, used when `sdkconfig` is first made |
